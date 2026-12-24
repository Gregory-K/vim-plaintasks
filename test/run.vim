" Test runner
" Language: PlainTasks
" Maintainer: Gregory.K
" Description: Runs every Test_*() function of the test/*_test.vim files.
" Usage: vim -u NONE -i NONE -n -es -S test/run.vim
"
" Exits with an error code if any test fails.

set nocompatible
set encoding=utf-8
scriptencoding utf-8

" Load this repository only, not an installed copy of the plugin
let s:root = expand('<sfile>:p:h:h')
let &runtimepath = escape(s:root, ' ,') . ',' . escape($VIMRUNTIME, ' ,')
set packpath=
filetype plugin on

" Run a test in a new buffer and return its errors.
function! s:RunTest(name) abort
    let v:errors = []
    enew!
    setfiletype plaintasks
    try
        call call(a:name, [])
    catch
        call add(v:errors, v:throwpoint . ': ' . v:exception)
    endtry
    return copy(v:errors)
endfunc

for s:file in glob(s:root . '/test/*_test.vim', 1, 1)
    execute 'source ' . fnameescape(s:file)
endfor

let s:report = []
let s:failed = 0
let s:names = map(getcompletion('Test_', 'function'),
    \ {_, name -> substitute(name, '(.*$', '', '')})

for s:name in s:names
    let s:errors = s:RunTest(s:name)
    call add(s:report, (empty(s:errors) ? 'ok      ' : 'FAILED  ') . s:name)
    call extend(s:report, map(s:errors, {_, error -> '    ' . error}))
    let s:failed += !empty(s:errors)
endfor

call add(s:report, len(s:names) . ' tests, ' . s:failed . ' failed')

" Silent mode shows no messages, but ':print' still writes to the terminal
enew!
call setline(1, s:report)
%print

if s:failed > 0 || empty(s:names)
    cquit
endif
qall!
