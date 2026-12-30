
let s:session_path = g:sessions_path . '/'

function s:validate_session_path()
  if !isdirectory(s:session_path)
    return mkdir(s:session_path, 'p')
  endif
  return 1
endfunction

function! sessions#Save() abort
  if !s:validate_session_path()
    echoerr 'sessions: Folder "' . s:session_path . '" is invalid'
    return -1
  endif

  " Announce intent to save — subscribers handle their own state
  doautocmd User SessionSavePre

  " if session name is not provided as function argument ask for it
  silent execute "wall"
  let session_name = input("Enter save session name:", s:session_path, "file")
  if empty(session_name)
    return
  endif

  execute 'mksession! ' . fnameescape(session_name)
endfunction

function! sessions#Browse() abort
  if !s:validate_session_path()
    echoerr 'sessions: Folder "' . s:session_path . '" is invalid'
    return -1
  endif

  silent! execute "Ex " . s:session_path
endfunction

function! sessions#Load() abort
  if !s:validate_session_path()
    echoerr 'sessions: Folder "' . s:session_path . '" is invalid'
    return -1
  endif

  let l:path = input('Load session:', s:session_path, 'file')
  if !empty(l:path)
    call sessions#LoadFile(l:path)
  endif
endfunction

function! sessions#LoadFile(path) abort
  let l:path = fnamemodify(a:path, ':p')
  if !filereadable(l:path)
    throw 'sessions: Cannot read ' . l:path
  endif

  " Check hidden and unnamed buffers before changing anything.
  for l:nr in range(1, bufnr('$'))
    if bufloaded(l:nr) && getbufvar(l:nr, '&modified')
      throw 'sessions: Unsaved changes in buffer ' . l:nr . ' ' . bufname(l:nr)
    endif
    if has('nvim') && getbufvar(l:nr, '&buftype') ==# 'terminal'
      let l:job = getbufvar(l:nr, 'terminal_job_id')
      if !empty(l:job) && jobwait([l:job], 0)[0] == -1
        throw 'sessions: Running terminal in buffer ' . l:nr
      endif
    endif
  endfor

  if !empty(v:this_session)
    doautocmd User SessionSavePre
    execute 'mksession! ' . fnameescape(v:this_session)
  endif
  " Keep the new session free of buffers from the previous one.
  %bdelete
  execute 'source ' . fnameescape(l:path)
endfunction
