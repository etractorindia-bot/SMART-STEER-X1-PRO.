import { lazy, Suspense } from 'react';
import { Route, Routes } from 'react-router-dom';
import { Navigate } from 'react-router-dom';
import { AuthProvider } from './lib/auth';
import { Loading } from './components/ui';

const Login = lazy(() => import('./pages/Login'));
const Layout = lazy(() => import('./components/Layout'));
const Overview = lazy(() => import('./pages/Overview'));
const Fleet = lazy(() => import('./pages/Fleet'));
const Jobs = lazy(() => import('./pages/Jobs'));
const Fields = lazy(() => import('./pages/Fields'));
const Licences = lazy(() => import('./pages/Licences'));
const Users = lazy(() => import('./pages/Users'));
const Enquiries = lazy(() => import('./pages/Enquiries'));

export default function CloudApp() {
  return (
    <AuthProvider>
      <Suspense fallback={<Loading />}>
        <Routes>
          <Route path="/login" element={<Login />} />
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
      </Suspense>
    </AuthProvider>
  );
}
