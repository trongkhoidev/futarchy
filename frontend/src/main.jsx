import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import './index.css'
import App from './App.jsx'
import { AptosProvider } from './context/AptosContext'

createRoot(document.getElementById('root')).render(
  <StrictMode>
    <AptosProvider>
      <App />
    </AptosProvider>
  </StrictMode>,
)
