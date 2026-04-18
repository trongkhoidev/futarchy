import React, { useState } from 'react';

/**
 * Professional Tooltip for complex DeFi explanations.
 */
export const Tooltip = ({ text, children }) => {
  const [isVisible, setIsVisible] = useState(false);

  return (
    <div 
      className="relative inline-block"
      onMouseEnter={() => setIsVisible(true)}
      onMouseLeave={() => setIsVisible(false)}
    >
      {children}
      {isVisible && (
        <div className="absolute z-50 bottom-full left-1/2 -translate-x-1/2 mb-2 w-48 p-2 bg-black border border-white/10 rounded-lg shadow-2xl animate-in fade-in slide-in-from-bottom-1 duration-200">
          <p className="text-[10px] text-gray-300 leading-relaxed">
            {text}
          </p>
          <div className="absolute top-full left-1/2 -translate-x-1/2 border-8 border-transparent border-t-black" />
        </div>
      )}
    </div>
  );
};
