import { createChart, ColorType } from 'lightweight-charts';
import { useEffect, useRef } from 'react';

export default function PriceChart({ data, containerClassName = '' }) {
/**
 * Professional Dual-Line Chart for Futarchy Impact Analysis.
 * Visualizes Pass TWAP vs Fail TWAP.
 */
export default function PriceChart({ passData = [], failData = [], threshold = 50 }) {
  const chartContainerRef = useRef();

  useEffect(() => {
    if (!chartContainerRef.current) return;

    const chart = createChart(chartContainerRef.current, {
      layout: {
        background: { type: ColorType.Solid, color: 'transparent' },
        textColor: '#6b7280',
      },
      grid: {
        vertLines: { color: 'rgba(255, 255, 255, 0.05)' },
        horzLines: { color: 'rgba(255, 255, 255, 0.05)' },
      },
      width: chartContainerRef.current.clientWidth,
      height: 300,
    });

    // PASS Line (Violet/Brand)
    const passSeries = chart.addLineSeries({ 
      color: '#aa3bff', 
      lineWidth: 3,
      title: 'Pass Market',
    });
    
    // FAIL Line (Gray/Subtle)
    const failSeries = chart.addLineSeries({ 
      color: '#6b7280', 
      lineWidth: 2,
      lineStyle: 2, // Dashed
      title: 'Fail Market',
    });

    // Threshold Line (Horizontal dashed)
    const thresholdLine = chart.addLineSeries({
       color: 'rgba(170, 59, 255, 0.3)',
       lineWidth: 1,
       lineStyle: 3, // Dotted
       lastValueVisible: false,
       priceLineVisible: false,
    });

    // Data Sync (Mocking filling for visual demo if empty)
    const mockData = Array.from({ length: 20 }).map((_, i) => ({
      time: (Date.now() / 1000) - (20 - i) * 3600,
      value: 50 + Math.random() * 10,
    }));

    passSeries.setData(passData.length ? passData : mockData);
    failSeries.setData(failData.length ? failData : mockData.map(d => ({ ...d, value: d.value - 5 })));
    
    // Threshold line data
    thresholdLine.setData([
      { time: (Date.now() / 1000) - 20 * 3600, value: threshold },
      { time: Date.now() / 1000, value: threshold },
    ]);

    chart.timeScale().fitContent();

    const handleResize = () => {
      chart.applyOptions({ width: chartContainerRef.current.clientWidth });
    };

    window.addEventListener('resize', handleResize);
    return () => {
      window.removeEventListener('resize', handleResize);
      chart.remove();
    };
  }, [passData, failData, threshold]);

  return (
    <div className="relative group">
       <div ref={chartContainerRef} className="w-full" />
       {/* Legend Overlay */}
       <div className="absolute top-2 left-2 flex items-center space-x-4">
          <div className="flex items-center space-x-1.5">
             <div className="w-3 h-1 bg-brand rounded-full" />
             <span className="text-[10px] font-bold text-gray-400 uppercase tracking-widest">TWAP Pass</span>
          </div>
          <div className="flex items-center space-x-1.5 opacity-50">
             <div className="w-3 h-1 bg-gray-500 rounded-full border border-dashed border-gray-400" />
             <span className="text-[10px] font-bold text-gray-400 uppercase tracking-widest">TWAP Fail</span>
          </div>
       </div>
    </div>
  );
}
