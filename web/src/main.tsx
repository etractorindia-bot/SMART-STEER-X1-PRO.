import { lazy, StrictMode, Suspense } from 'react';
import { createRoot } from 'react-dom/client';
import { BrowserRouter, Route, Routes } from 'react-router-dom';
import { Loading } from './components/ui';
import './styles.css';

const Landing = lazy(() => import('./pages/Landing'));
const CloudApp = lazy(() => import('./CloudApp'));

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <BrowserRouter>
      <Suspense fallback={<Loading />}>
        <Routes>
          <Route path="/" element={<Landing />} />
          <Route path="/*" element={<CloudApp />} />
        </Routes>
      </Suspense>
    </BrowserRouter>
  </StrictMode>,
);
