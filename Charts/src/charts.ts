// The history chart. Swift computes and formats everything and calls the global render(json); this page only draws.
// Between calls it keeps no data of its own, only the one Chart.js chart.
import {
  _adapters,
  BarController,
  BarElement,
  Chart,
  Legend,
  LinearScale,
  LineController,
  LineElement,
  PointElement,
  Ticks,
  TimeScale,
  Tooltip,
  type ChartConfiguration,
  type ChartDataset,
  type Scale,
  type Tick,
} from 'chart.js';
import 'chartjs-adapter-date-fns';

Chart.register(BarController, BarElement, LinearScale, LineController, LineElement, PointElement, TimeScale, Legend, Tooltip);

type SeriesKey = 'health' | 'cycles' | 'temperature';

interface ChartInput {
  locale: string;
  xMin: number;
  xMax: number;
  series: Series[];
}

interface Series {
  key: SeriesKey;
  label: string;
  unit: string;
  yMin?: number;
  yMax?: number;
  batteries?: Point[][];
  days?: TempDay[];
}

interface Point {
  x: number;
  y: number;
  title: string;
  text: string;
}

interface TempDay {
  x: number;
  min: number;
  avg: number;
  max: number;
  title: string;
  text: string;
}

/// What each data item carries for the tooltip.
interface Raw {
  title: string;
  text: string;
}

/// Fields of our own on each dataset: which series it draws and how, so that it can be colored again.
interface Extra {
  seriesKey: SeriesKey;
  role: 'line' | 'bar' | 'average';
  inLegend: boolean;
  isAverage: boolean;
}

type Dataset = ChartDataset<'line' | 'bar', unknown[]> & Extra;

const seriesColors: Record<SeriesKey, string> = {
  health: '-apple-system-blue',
  cycles: '-apple-system-orange',
  temperature: '-apple-system-pink',
};

// Tick labels: Chart.js picks the unit and passes it as the format; Intl formats it in the page's locale.
let locale = 'ja';
const dateFormats: Record<string, Intl.DateTimeFormatOptions> = {
  day: { month: 'long', day: 'numeric' },
  month: { year: 'numeric', month: 'long' },
  year: { year: 'numeric' },
};
_adapters._date.override({
  format(time: number, format: string): string {
    return new Intl.DateTimeFormat(locale, dateFormats[format] ?? dateFormats.day).format(time);
  },
});

/// A system color keyword resolved for the current appearance: Chart.js needs concrete values.
function resolve(color: string): string {
  const probe = document.getElementById('probe')!;
  probe.style.color = color;
  return getComputedStyle(probe).color;
}

/// Points and bars on the first and last day, or at the top and bottom of an axis, would be cut in half by the
/// chart area; they may overflow it by this much instead.
const overflow = 6;

function datasets(series: Series, axis: string): Dataset[] {
  if (series.key === 'temperature') {
    const days = series.days ?? [];
    return [
      {
        type: 'bar',
        label: series.label,
        data: days.map((d) => ({ x: d.x, y: [d.min, d.max], title: d.title, text: d.text })),
        yAxisID: axis,
        clip: overflow,
        borderWidth: 0,
        maxBarThickness: 12,
        seriesKey: series.key,
        role: 'bar',
        inLegend: true,
        isAverage: false,
      },
      {
        type: 'line',
        label: series.label,
        data: days.map((d) => ({ x: d.x, y: d.avg })),
        yAxisID: axis,
        clip: overflow,
        showLine: false,
        pointRadius: 3,
        pointHoverRadius: 4,
        seriesKey: series.key,
        role: 'average',
        inLegend: false,
        isAverage: true,
      },
    ];
  }
  // One line per battery, all in the series color; only the first is in the legend.
  return (series.batteries ?? []).map((points, index) => ({
    type: 'line',
    label: series.label,
    data: points,
    yAxisID: axis,
    clip: overflow,
    borderWidth: 2,
    pointRadius: 3,
    pointHoverRadius: 4,
    seriesKey: series.key,
    role: 'line',
    inLegend: index === 0,
    isAverage: false,
  }));
}

/// Sets every color from the system color keywords. Hover colors are set too: Chart.js derives them with
/// @kurkle/color, which cannot read the color() form getComputedStyle gives for color-mix().
function paint(data: { datasets: unknown[] }, options: Chart['options']): void {
  const label = resolve('-apple-system-label');
  const tick = resolve('-apple-system-secondary-label');
  const grid = resolve('-apple-system-separator');
  for (const dataset of data.datasets as Dataset[]) {
    const color = dataset.role === 'bar'
      ? resolve(`color-mix(in srgb, ${seriesColors[dataset.seriesKey]} 40%, transparent)`)
      : resolve(seriesColors[dataset.seriesKey]);
    Object.assign(dataset, {
      backgroundColor: color,
      borderColor: color,
      hoverBackgroundColor: color,
      hoverBorderColor: color,
    });
  }
  for (const scale of Object.values(options.scales ?? {})) {
    if (!scale) continue;
    if (scale.grid) scale.grid.color = grid;
    if (scale.ticks) scale.ticks.color = tick;
  }
  const plugins = options.plugins!;
  plugins.legend!.labels!.color = label;
  Object.assign(plugins.tooltip!, {
    backgroundColor: resolve('-apple-system-control-background'),
    borderColor: grid,
    titleColor: label,
    bodyColor: label,
  });
}

function axis(series: Series, position: 'left' | 'right') {
  return {
    type: 'linear' as const,
    position,
    min: series.yMin,
    max: series.yMax,
    // Only the left axis draws horizontal grid lines.
    grid: { drawOnChartArea: position === 'left' },
    ticks: {
      // Cycle counts are whole numbers; close values would otherwise get steps such as 455.5.
      precision: series.key === 'cycles' ? 0 : undefined,
      callback(this: Scale, value: number | string, index: number, ticks: Tick[]) {
        return Ticks.formatters.numeric.call(this, Number(value), index, ticks) + series.unit;
      },
    },
  };
}

let chart: Chart | undefined;

function render(json: string): void {
  const input = JSON.parse(json) as ChartInput;
  locale = input.locale;
  // A legend entry for a series with no records still needs a dataset.
  const data = {
    datasets: input.series.flatMap((series, index) => {
      const sets = datasets(series, index === 0 ? 'y' : 'y1');
      return sets.length > 0 ? sets : datasets({ ...series, batteries: [[]] }, index === 0 ? 'y' : 'y1');
    }),
  };
  const [left, right] = input.series;
  const options: ChartConfiguration<'line'>['options'] = {
    locale: input.locale,
    animation: false,
    responsive: true,
    maintainAspectRatio: false,
    interaction: { mode: 'x', intersect: false },
    font: { family: '-apple-system, system-ui' },
    scales: {
      x: {
        type: 'time',
        min: input.xMin,
        max: input.xMax,
        time: {
          minUnit: 'day',
          displayFormats: { day: 'day', week: 'day', month: 'month', quarter: 'month', year: 'year' },
        },
        grid: {},
        ticks: { maxRotation: 0 },
      },
      y: left ? axis(left, 'left') : { display: false },
      y1: right ? axis(right, 'right') : { display: false },
    },
    plugins: {
      legend: {
        onClick: () => {},
        labels: {
          filter: (item, chartData) => (chartData.datasets[item.datasetIndex ?? 0] as unknown as Extra).inLegend,
        },
      },
      tooltip: {
        filter: (item) => !(item.dataset as unknown as Extra).isAverage,
        borderWidth: 1,
        callbacks: {
          title: (items) => (items[0]?.raw as Raw | undefined)?.title ?? '',
          label: (item) => (item.raw as Raw).text,
        },
      },
    },
  };
  // Colored before the chart is made or updated: points made without colors kept the default gray.
  paint(data, options as Chart['options']);
  if (chart) {
    chart.data = data as Chart['data'];
    chart.options = options as Chart['options'];
    // Animation is off, so the default mode is immediate; 'none' leaves the points' shared options as they were.
    chart.update();
  } else {
    const canvas = document.querySelector('canvas')!;
    chart = new Chart(canvas, { type: 'line', data: data as ChartConfiguration<'line'>['data'], options });
  }
}

// The appearance can reach this page after a render sent for it, so the chart is colored again when it does.
matchMedia('(prefers-color-scheme: dark)').addEventListener('change', () => {
  if (!chart) return;
  paint(chart.data, chart.options);
  chart.update();
});

// The bundle is an IIFE; Swift calls render(json) as a global.
(globalThis as unknown as { render: typeof render }).render = render;
