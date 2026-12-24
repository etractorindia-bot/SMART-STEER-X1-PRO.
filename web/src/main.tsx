import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom';
import { AuthProvider } from './lib/auth';
import Landing from './pages/Landing';
import Login from './pages/Login';
import Privacy from './pages/Privacy';
import DeleteAccount from './pages/DeleteAccount';
import Layout from './components/Layout';
import Overview from './pages/Overview';
import Fleet from './pages/Fleet';
import Jobs from './pages/Jobs';
import Fields from './pages/Fields';
import Licences from './pages/Licences';
import Users from './pages/Users';
import Enquiries from './pages/Enquiries';
import './styles.css';

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <AuthProvider>
      <BrowserRouter>
        <Routes>
          <Route path="/" element={<Landing />} />
          <Route path="/login" element={<Login />} />
          <Route path="/privacy" element={<Privacy />} />
          <Route path="/delete-account" element={<DeleteAccount />} />
          <Route path="/app" element={<Layout />}>
            <Route index element={<Overview />} />
            <Route path="fleet" element={<Fleet />} />
            <Route path="jobs" element={<Jobs />} />
            <Route path="fields" element={<Fields />} />
            <Route path="licences" element={<Licences />} />
            <Route path="users" element={<Users />} />
            <Route path="enquiries" element={<Enquiries />} />
          </Route>
          <Route path="*" element={<Navigate to="/" replace />} />
        </Routes>
      </BrowserRouter>
    </AuthProvider>
  </StrictMode>,
);
