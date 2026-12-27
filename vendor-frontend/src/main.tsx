import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import App from './App'
import './vendor-application.css'
import './vendor-business-profiles.css'
import './vendor-quotes.css'
import './vendor-work-orders.css'
import './vendor-portfolio.css'
import './vendor-availability.css'

createRoot(document.getElementById('root')!).render(
  <StrictMode><App /></StrictMode>,
)
