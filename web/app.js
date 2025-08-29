(function(){
  const { useEffect, useState } = React;

  function useHealth(funcUrl){
    const [state, setState] = useState({ loading: true });
    useEffect(()=>{
      let cancelled=false;
      fetch(funcUrl + '/api/health')
        .then(r=>r.json())
        .then(d=>!cancelled && setState({ loading:false, data:d }))
        .catch(e=>!cancelled && setState({ loading:false, error:String(e) }))
      return ()=>{ cancelled=true }
    },[funcUrl]);
    return state;
  }

  function App(){
    const funcBase = 'https://aibroker-dev-func.azurewebsites.net';
    const { loading, data, error } = useHealth(funcBase);
    const [email, setEmail] = useState(localStorage.getItem('email') || '');
    const [account, setAccount] = useState(null);
    const [busy, setBusy] = useState(false);
    const [amount, setAmount] = useState(100);

    async function ensureAccount(){
      if(!email) return;
      setBusy(true);
      try{
        await fetch(funcBase + '/api/account', { method:'POST', headers:{'Content-Type':'application/json'}, body: JSON.stringify({ email }) });
        const r = await fetch(funcBase + '/api/account?email=' + encodeURIComponent(email));
        const j = await r.json();
        setAccount(j);
      } finally { setBusy(false); }
    }

    async function startDeposit(){
      try{
        setBusy(true);
        const r = await fetch(funcBase + '/api/checkout/session', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ email, amount: Math.round(Number(amount) * 100), currency: 'usd', successUrl: window.location.origin + '/success', cancelUrl: window.location.origin + '/' })
        });
        const j = await r.json();
        if(j.url){ window.location = j.url; } else { alert(j.error || 'Deposit unavailable'); }
      } finally { setBusy(false); }
    }

    async function withdraw(){
      try{
        setBusy(true);
        const r = await fetch(funcBase + '/api/withdraw', { method:'POST', headers:{'Content-Type':'application/json'}, body: JSON.stringify({ email, amount: Math.round(Number(amount) * 100) }) });
        const j = await r.json();
        if(j.ok){ setAccount({ email, balance_cents: j.balance_cents, currency: j.currency }); } else { alert(j.error || 'Withdrawal failed'); }
      } finally { setBusy(false); }
    }

    return React.createElement('div', { className:'wrap' },
      React.createElement('header', null,
        React.createElement('h1', null, 'AI Broker'),
        React.createElement('div', null, error ? React.createElement('span',{className:'err'},'Backend: Unavailable') : React.createElement('span',{className:'ok'},'Backend: Online'))
      ),
      React.createElement('div', { className:'grid' },
        React.createElement('div', { className:'card' },
          React.createElement('h3', null, 'Your Account'),
          React.createElement('div', null,
            React.createElement('label', {className:'muted'}, 'Email '), ' ',
            React.createElement('input', { style:{width:260, marginRight:8}, type:'email', value:email, placeholder:'you@example.com', onChange:e=>{ setEmail(e.target.value); localStorage.setItem('email', e.target.value); } }),
            React.createElement('button', { className:'secondary', onClick:ensureAccount, disabled:!email || busy }, 'Load / Create')
          ),
          React.createElement('p', null, 'Balance: ', React.createElement('strong', null,
            account ? ('$' + (account.balance_cents/100).toFixed(2)) : '$0.00'
          )),
          React.createElement('div', { style:{marginTop:8}},
            React.createElement('label', {className:'muted'}, 'Amount $ '),
            React.createElement('input', { style:{width:120, marginRight:8}, type:'number', min:1, value:amount, onChange:e=>setAmount(e.target.value) }),
            React.createElement('button', { onClick:startDeposit, disabled:busy || !email }, busy?'Please wait…':'Deposit with Card'), ' ',
            React.createElement('button', { className:'danger', onClick:withdraw, disabled:busy || !email }, 'Withdraw')
          ),
          React.createElement('small', null, 'Card payments processed by Stripe Checkout (demo).')
        ),
        React.createElement('div', { className:'card' },
          React.createElement('h3', null, 'Autopilot'),
          React.createElement('p', null, 'Let the ML strategy trade on your behalf.'),
          React.createElement('div', null,
            React.createElement('button', {className:'secondary'}, 'Start Autopilot'), ' ',
            React.createElement('button', {className:'secondary'}, 'Stop Autopilot')
          ),
          React.createElement('small', null, 'For demo purposes; real trading requires broker integration and compliance.')
        )
      )
    );
  }

  ReactDOM.createRoot(document.getElementById('root')).render(React.createElement(App));
})();
