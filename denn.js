const btnDesnutricao = document.getElementById('btnDesnutricao');
const btnHospital = document.getElementById('btnHospital');
const formDesnutricao = document.getElementById('formDesnutricao');
const formHospital = document.getElementById('formHospital');

btnDesnutricao?.addEventListener('click', () => {
  formDesnutricao.style.display = 'block'; formHospital.style.display = 'none';
  btnDesnutricao.classList.add('active'); btnHospital.classList.remove('active');
});
btnHospital?.addEventListener('click', () => {
  formDesnutricao.style.display = 'none'; formHospital.style.display = 'block';
  btnHospital.classList.add('active'); btnDesnutricao.classList.remove('active');
});

async function enviarDenuncia(form, tipo) {
  const msg = form.querySelector('.success');
  const button = form.querySelector('button[type="submit"]');
  msg.textContent = '';
  button.disabled = true;
  try {
    await window.vfReady;
    const { data: { user }, error: authError } = await vf.client.auth.getUser();
    if (authError || !user) throw new Error('Entre na sua conta para enviar uma denúncia.');
    let payload;
    if (tipo === 'child_nutrition') {
      payload = {
        submitted_by: user.id, report_type: tipo,
        child_name: document.getElementById('nomeCrianca').value.trim(),
        child_age_years: Number(document.getElementById('idadeCrianca').value),
        locality: document.getElementById('localidade').value.trim(),
        description: document.getElementById('descricao').value.trim()
      };
    } else {
      payload = {
        submitted_by: user.id, report_type: 'health_facility',
        facility_name: document.getElementById('hospital').value.trim(),
        description: document.getElementById('problemaHospital').value.trim(),
        reporter_name: document.getElementById('nomeDenunciante').value.trim() || null,
        reporter_contact: document.getElementById('contato').value.trim() || null
      };
    }
    const { error } = await vf.client.from('reports').insert(payload);
    if (error) throw error;
    form.reset(); msg.textContent = 'Denúncia enviada com segurança.';
  } catch (e) { console.error(e); msg.textContent = e.message || 'Não foi possível enviar a denúncia.'; }
  finally { button.disabled = false; }
}
formDesnutricao?.addEventListener('submit', e => { e.preventDefault(); enviarDenuncia(formDesnutricao, 'child_nutrition'); });
formHospital?.addEventListener('submit', e => { e.preventDefault(); enviarDenuncia(formHospital, 'health_facility'); });
