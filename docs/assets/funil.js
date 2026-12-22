/* funil.js · eventos GA4, formulário da isca e "que dia é hoje" da Quaresma.
   Carrega depois de salmo.js. Tudo aqui é melhoria progressiva: sem JS
   os links funcionam e o texto fixo da página continua certo. */
(function(){
  'use strict';
  var ev = function(name, params){ if (typeof gtag === 'function') gtag('event', name, params || {}); };
  var path = location.pathname;

  /* ── CLIQUES COM EVENTO ──
     <a data-ev="checkout_click" data-cta-position="hero" data-price="14.90">
     Todo data-* vira parâmetro (data-cta-position → cta_position). */
  document.addEventListener('click', function(e){
    var a = e.target.closest('[data-ev]');
    if (!a) return;
    var p = { page_path: path };
    Object.keys(a.dataset).forEach(function(k){
      if (k !== 'ev') p[k.replace(/[A-Z]/g, function(c){ return '_' + c.toLowerCase(); })] = a.dataset[k];
    });
    ev(a.dataset.ev, p);
  });

  /* ── FORMULÁRIO DA ISCA ──
     Enquanto o action for o marcador, NÃO finge sucesso: avisa que o
     e-mail não foi guardado e oferece o PDF direto. */
  var PLACEHOLDER = '#BREVO_FORM_ACTION';
  var DONE = '/comecar-o-dia/obrigado/';

  document.querySelectorAll('form[data-lead]').forEach(function(form){
    var email = form.querySelector('input[type=email]');
    var consent = form.querySelector('input[type=checkbox]');
    var btn = form.querySelector('button[type=submit]');
    var msg = form.querySelector('.lead-msg');

    function fieldErr(input, text){
      var out = document.getElementById(input.getAttribute('aria-describedby').split(' ')[0]);
      out.textContent = text;
      input.setAttribute('aria-invalid', text ? 'true' : 'false');
    }

    form.addEventListener('submit', function(e){
      e.preventDefault();
      msg.textContent = '';
      var bad = null;
      if (!email.value.trim()) { fieldErr(email, 'Escreva o seu e-mail para receber o PDF.'); bad = bad || email; }
      else if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.value.trim())) { fieldErr(email, 'Confira o e-mail: falta o @ ou o final, como .com ou .com.br.'); bad = bad || email; }
      else fieldErr(email, '');
      if (!consent.checked) { fieldErr(consent, 'Marque a caixa para a gente poder mandar o e-mail.'); bad = bad || consent; }
      else fieldErr(consent, '');
      if (bad) { bad.focus(); return; }

      var action = form.getAttribute('action');
      if (action === PLACEHOLDER) {
        msg.innerHTML = 'O envio por e-mail ainda não está ligado, então o seu endereço <b>não foi guardado</b>. ' +
          'Enquanto isso, <a href="/comecar-o-dia/baixar/">baixe o PDF direto por aqui</a>.';
        return;
      }

      var label = btn.textContent;
      btn.setAttribute('aria-busy', 'true'); btn.disabled = true; btn.textContent = 'Enviando…';
      /* ponytail: no-cors devolve resposta opaca, só detecta falha de rede.
         Fase 5: se o Brevo aceitar CORS, ler a resposta e tratar erro dele. */
      fetch(action, { method: 'POST', body: new FormData(form), mode: 'no-cors' })
        .then(function(){
          var go = function(){ location.href = DONE; };
          var t = setTimeout(go, 1200);
          ev('lead_submit', { form_location: form.dataset.lead, page_path: path,
            event_callback: function(){ clearTimeout(t); go(); } });
          if (typeof gtag !== 'function') { clearTimeout(t); go(); }
        })
        .catch(function(){
          btn.removeAttribute('aria-busy'); btn.disabled = false; btn.textContent = label;
          msg.textContent = 'Não deu para enviar agora. Confira a sua internet e tente de novo; o que você escreveu continua aí.';
        });
    });
  });

  /* ── QUE DIA DA QUARESMA É HOJE ──
     Conta como o e-book sugere: de segunda a sábado, domingo é descanso.
     Assim o Dia 40 cai no Sábado Santo. Lê títulos e salmos da própria
     lista #dias, então não há uma segunda cópia dos dados. */
  var box = document.getElementById('hoje');
  if (box) {
    var D = function(m, d){ return new Date(2027, m - 1, d); };
    var start = D(2, 10), easter = D(3, 28);
    var now = new Date(); now.setHours(0, 0, 0, 0);
    var dayMs = 864e5;
    var fmt = function(d){ return d.toLocaleDateString('pt-BR', { day: 'numeric', month: 'long' }); };
    var html;
    if (now < start) {
      var left = Math.round((start - now) / dayMs);
      html = 'Hoje, ' + fmt(now) + ', ' + (left === 1 ? 'falta <b>1 dia</b>' : 'faltam <b>' + left + ' dias</b>') +
        ' para a Quarta-feira de Cinzas. O Dia 1 é <b>' + fmt(start) + '</b>.';
    } else if (now <= easter) {
      var n = 0;
      for (var d = new Date(start); d <= now; d.setDate(d.getDate() + 1)) if (d.getDay() !== 0) n++;
      if (now.getTime() === easter.getTime()) html = 'Hoje é <b>Páscoa</b>. O e-book termina com uma página para este dia.';
      else {
        var li = document.querySelectorAll('#dias li')[Math.min(n, 40) - 1];
        var what = li ? ': ' + li.querySelector('.t').lastChild.textContent + ', ' + li.querySelector('.ps').textContent : '';
        html = (now.getDay() === 0 ? 'Hoje é domingo, dia de descanso. Amanhã segue o ' : 'Hoje é o ') +
          '<b>Dia ' + (now.getDay() === 0 ? n + 1 : n) + '</b>' + (now.getDay() === 0 ? '' : what) +
          '. Chegou agora? Comece do Dia 1 ou do dia de hoje, como preferir.';
      }
    } else {
      html = 'A Quaresma de 2027 terminou na Páscoa, ' + fmt(easter) + '. Esta página volta com as datas de 2028.';
    }
    box.innerHTML = html;
  }
})();
