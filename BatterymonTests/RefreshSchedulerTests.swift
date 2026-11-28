import Foundation
import Testing
@testable import Batterymon

private let mac = "MAC-UUID", a = "UDID-A", b = "UDID-B"

/// Hands over the scheduler's results one at a time, so that a test can wait for a fetch to finish.
private final class Results {
    private var iterator: AsyncStream<DeviceID>.Iterator

    init(_ scheduler: RefreshScheduler<TestClock>) {
        let (stream, continuation) = AsyncStream.makeStream(of: DeviceID.self)
        iterator = stream.makeAsyncIterator()
        scheduler.onResult = { id, _ in continuation.yield(id) }
    }

    func next() async -> DeviceID? {
        // An isolated property cannot be passed inout across the await; the copy shares the stream.
        var iterator = self.iterator
        defer { self.iterator = iterator }
        return await iterator.next(isolation: #isolation)
    }
}

private final class Now {
    var date = Date(timeIntervalSinceReferenceDate: 0)
}

// Skips are checked through `fetching`, which the scheduler fills before it starts each fetch.
@Suite(.timeLimit(.minutes(1)))
struct RefreshSchedulerTests {
    private let clock = TestClock()
    private let source = FakeBatterySource()
    private let now = Now()

    private func makeScheduler(_ group: RefreshScheduler<TestClock>.Group) -> (RefreshScheduler<TestClock>, Results) {
        let scheduler = RefreshScheduler(group: group, clock: clock, now: { [now] in now.date }, source: source)
        return (scheduler, Results(scheduler))
    }

    /// Moves the clock and the date together, as while the Mac is awake.
    private func pass(_ seconds: Int) {
        now.date += TimeInterval(seconds)
        clock.advance(by: .seconds(seconds))
    }

    private func at(_ seconds: Int) -> TestClock.Instant {
        TestClock.Instant(offset: .seconds(seconds))
    }

    @Test func macFetchesEvery30SecondsWithoutASkipRule() async {
        let (scheduler, results) = makeScheduler(.mac(mac))
        scheduler.start()
        #expect(await results.next() == mac)
        #expect(scheduler.nextPeriodicFetch == at(30))
        pass(30)
        #expect(await results.next() == mac)
        pass(30)
        #expect(await results.next() == mac)
        #expect(scheduler.nextPeriodicFetch == at(90))
        #expect(source.calls == [mac, mac, mac])
    }

    @Test func macSkipsWakeAndWindowShownAfterARecentSuccess() async {
        let (scheduler, results) = makeScheduler(.mac(mac))
        scheduler.start()
        _ = await results.next()
        now.date += 58
        scheduler.didWake()
        scheduler.mainWindowChanged(visible: true)
        #expect(scheduler.fetching.isEmpty)
        now.date += 1  // 59 s since the last success
        scheduler.didWake()
        #expect(scheduler.fetching == [mac])
        _ = await results.next()
        now.date += 59
        scheduler.mainWindowChanged(visible: false)
        scheduler.mainWindowChanged(visible: true)
        #expect(scheduler.fetching == [mac])
        _ = await results.next()
    }

    @Test func macIgnoresReloadAndConnects() async {
        let (scheduler, results) = makeScheduler(.mac(mac))
        scheduler.start()
        _ = await results.next()
        now.date += 60
        scheduler.reload()
        scheduler.deviceConnected(a)
        #expect(scheduler.fetching.isEmpty)
        #expect(scheduler.nextPeriodicFetch == at(30))
    }

    @Test func externalIntervalFollowsTheAppAndTheMainWindow() {
        let (scheduler, _) = makeScheduler(.external)
        scheduler.start()
        #expect(scheduler.nextPeriodicFetch == at(3600))
        scheduler.mainWindowChanged(visible: true)
        #expect(scheduler.nextPeriodicFetch == at(600))
        scheduler.appActiveChanged(true)
        #expect(scheduler.nextPeriodicFetch == at(60))
        scheduler.mainWindowChanged(visible: false)  // minimized or closed
        #expect(scheduler.nextPeriodicFetch == at(3600))
        scheduler.appActiveChanged(false)
        scheduler.appActiveChanged(true)  // frontmost without the main window
        #expect(scheduler.nextPeriodicFetch == at(3600))
    }

    @Test func aShorterIntervalAlreadyDueFetchesAtOnce() async {
        let (scheduler, results) = makeScheduler(.external)
        scheduler.start()
        scheduler.deviceConnected(a)
        _ = await results.next()
        scheduler.mainWindowChanged(visible: true)  // skipped: a was just fetched
        #expect(scheduler.fetching.isEmpty)
        pass(300)
        scheduler.appActiveChanged(true)  // due at 60 s, already passed
        #expect(await results.next() == a)
        #expect(scheduler.nextPeriodicFetch == at(360))
    }

    @Test func reloadFetchesEveryOnlineDeviceAndRestartsTheTimer() async {
        let (scheduler, results) = makeScheduler(.external)
        scheduler.start()
        scheduler.deviceConnected(a)
        scheduler.deviceConnected(b)
        _ = await results.next()
        _ = await results.next()
        scheduler.deviceDisconnected(b)
        pass(1800)
        scheduler.reload()
        #expect(scheduler.fetching == [a])
        _ = await results.next()
        #expect(scheduler.nextPeriodicFetch == at(5400))
    }

    @Test func everyFetchSkipsARecentSuccessButNotAFailure() async {
        let (scheduler, results) = makeScheduler(.external)
        scheduler.start()
        scheduler.mainWindowChanged(visible: true)
        scheduler.appActiveChanged(true)  // every 1 min
        pass(40)
        source.fail(b)
        scheduler.deviceConnected(a)
        scheduler.deviceConnected(b)
        #expect(scheduler.fetching == [a, b])
        _ = await results.next()
        _ = await results.next()
        pass(20)  // the timer: a succeeded 20 s ago, b failed
        #expect(await results.next() == b)
        #expect(scheduler.fetching.isEmpty)
        #expect(source.calls.sorted() == [a, b, b])
    }

    @Test func aDeviceBeingFetchedIsNotRequestedAgain() async {
        let (scheduler, results) = makeScheduler(.external)
        scheduler.start()
        source.hold(a)
        scheduler.deviceConnected(a)
        now.date += 60
        scheduler.deviceConnected(a)
        scheduler.reload()
        source.release(a)
        #expect(await results.next() == a)
        #expect(scheduler.fetching.isEmpty)
        #expect(source.calls == [a])
    }

    @Test func aSuccessCountsFromTheStartOfItsFetch() async {
        let (scheduler, results) = makeScheduler(.external)
        scheduler.start()
        scheduler.mainWindowChanged(visible: true)
        scheduler.appActiveChanged(true)  // every 1 min
        source.hold(a)
        scheduler.deviceConnected(a)
        pass(5)  // the fetch takes 5 s
        source.release(a)
        _ = await results.next()
        pass(55)  // the timer, 60 s after the fetch started
        #expect(await results.next() == a)
    }

    @Test func theFetchOnWakeIsNotSkippedAfterASleep() async {
        let (scheduler, results) = makeScheduler(.mac(mac))
        scheduler.start()
        _ = await results.next()
        now.date += 10
        scheduler.didWake()  // a 10 s nap: the success is still recent
        #expect(scheduler.fetching.isEmpty)
        now.date += 8 * 3600  // the clock stands still while the Mac sleeps
        scheduler.didWake()
        #expect(scheduler.fetching == [mac])
        _ = await results.next()
        #expect(scheduler.nextPeriodicFetch == at(30))
    }
}
