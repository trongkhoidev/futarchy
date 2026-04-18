import { Routes, Route } from 'react-router-dom';
import Layout from './components/Layout';
import Dashboard from './pages/Dashboard';
import ProposalDetail from './pages/ProposalDetail';
import Portfolio from './pages/Portfolio';
import Monitoring from './pages/Monitoring';
import CreateProposal from './pages/CreateProposal';
import { Governance } from './pages/Governance';
import { useAptos } from './context/AptosContext';
import { fetchGovernanceConfig } from './lib/aptos';
import { useStore } from './stores/useStore';
import { useEffect } from 'react';

function App() {
  const { aptos } = useAptos();
  const setGovernanceConfig = useStore((state) => state.setGovernanceConfig);

  useEffect(() => {
    if (aptos) {
      fetchGovernanceConfig(aptos).then((config) => {
        if (config) setGovernanceConfig(config);
      });
    }
  }, [aptos, setGovernanceConfig]);

  return (
    <Routes>
      <Route element={<Layout />}>
        <Route path="/" element={<Dashboard />} />
        <Route path="/proposal/:id" element={<ProposalDetail />} />
        <Route path="/portfolio" element={<Portfolio />} />
        <Route path="/monitoring" element={<Monitoring />} />
        <Route path="/governance" element={<Governance />} />
        <Route path="/create" element={<CreateProposal />} />
      </Route>
    </Routes>
  );
}

export default App;
