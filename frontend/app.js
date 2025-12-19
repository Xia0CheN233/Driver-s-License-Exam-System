// Minimal frontend behavior for prototype
document.addEventListener('DOMContentLoaded', ()=>{
  const nav = document.querySelectorAll('.nav button')
  nav.forEach(b=>b.addEventListener('click', ()=>{
    const v = b.getAttribute('data-view')
    if(!v) return
    document.querySelectorAll('.view').forEach(x=>x.style.display='none')
    const el = document.getElementById('view-'+v)
    if(el) el.style.display = ''
  }))

  // login
  const loginForm = document.getElementById('login-form')
  if(loginForm) loginForm.addEventListener('submit', async (e)=>{
    e.preventDefault()
    const fd = new FormData(loginForm)
    const body = {username: fd.get('username'), password: fd.get('password')}
    const res = await fetch('/api/auth/login', {method:'POST', headers:{'Content-Type':'application/json'}, body: JSON.stringify(body)})
    const j = await res.json()
    const msg = document.getElementById('login-msg')
    if(res.ok){
      msg.textContent = 'µÇÂ¼³É¹¦'
      localStorage.setItem('token', j.access_token)
      document.getElementById('current-user').textContent = fd.get('username')
    } else {
      msg.textContent = j.msg || 'µÇÂ¼Ê§°Ü'
    }
  })

  // load users when clicking users
  const btnUsers = document.querySelector('button[data-view="users"]')
  if(btnUsers) btnUsers.addEventListener('click', loadUsers)
  const btnDashboard = document.querySelector('button[data-view="dashboard"]')
  if(btnDashboard) btnDashboard.addEventListener('click', loadStats)

  // logout
  const btnLogout = document.getElementById('btn-logout')
  if(btnLogout) btnLogout.addEventListener('click', ()=>{
    localStorage.removeItem('token')
    document.getElementById('current-user').textContent = ''
    alert('ÒÑµÇ³ö')
  })

  // modal close
  const modalClose = document.getElementById('modal-close')
  if(modalClose) modalClose.addEventListener('click', ()=>{toggleModal(false)})

  // questions & exams buttons
  document.getElementById('btn-new-question').addEventListener('click', ()=>{openQuestionModal()})
  document.getElementById('btn-new-exam').addEventListener('click', ()=>{openExamModal()})
})

async function loadUsers(){
  const t = localStorage.getItem('token')
  const headers = t? {'Authorization':'Bearer '+t} : {}
  const res = await fetch('/api/users', {headers})
  if(!res.ok){
    console.warn('users fetch failed')
    return
  }
  const j = await res.json()
  const tbody = document.querySelector('#users-table tbody')
  tbody.innerHTML = ''
  (j.items||[]).forEach(u=>{
    const tr = document.createElement('tr')
    tr.innerHTML = `<td>${u.id}</td><td>${u.username}</td><td>${u.nickname||''}</td><td>${u.role||''}</td><td><button>Edit</button></td>`
    tbody.appendChild(tr)
  })
}
