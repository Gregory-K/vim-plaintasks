" Tests for ToggleTaskDone() and ToggleTaskCancelled()
" Language: PlainTasks
" Maintainer: Gregory.K
" Description: Run them with test/run.vim.
"
" An odd number of @toggle tags leaves the task paused, so its time does not
" depend on the current date. Most tests here rely on that.

scriptencoding utf-8

let s:date = '\d\{4}-\d\d-\d\d \d\d:\d\d'

" Finish a paused task and return the content of its time tag.
function! s:TimeOf(tags) abort
    call setline(1, "\t- one " . a:tags)
    call ToggleTaskDone()
    return matchstr(getline(1), '@lasted(\zs[^)]*\ze)$')
endfunc

function! Test_toggle_done_without_start() abort
    call setline(1, "\t- one @high")
    call ToggleTaskDone()
    call assert_match('^\t+ one @high @done (' . s:date . ')$', getline(1))
    call ToggleTaskDone()
    call assert_equal("\t- one @high", getline(1))
endfunc

function! Test_toggle_cancelled_without_start() abort
    call setline(1, "\t- one")
    call ToggleTaskCancelled()
    call assert_match('^\tx one @cancelled (' . s:date . ')$', getline(1))
    call ToggleTaskCancelled()
    call assert_equal("\t- one", getline(1))
endfunc

function! Test_toggle_done_and_reopen_with_time() abort
    let task = 'one @started(2026-12-23 10:00) @toggle(2026-12-23 10:36)'
    call setline(1, "\t- " . task)
    call ToggleTaskDone()
    call assert_match('^\t+ ' . task . ' @done (' . s:date .
        \ ') @lasted(0:36)$', getline(1))
    call ToggleTaskDone()
    call assert_equal("\t- " . task, getline(1))
endfunc

function! Test_toggle_cancelled_and_reopen_with_time() abort
    let task = 'one @started(2026-12-23 10:00) @toggle(2026-12-23 10:36)'
    call setline(1, "\t- " . task)
    call ToggleTaskCancelled()
    call assert_match('^\tx ' . task . ' @cancelled (' . s:date .
        \ ') @wasted(0:36)$', getline(1))
    call ToggleTaskCancelled()
    call assert_equal("\t- " . task, getline(1))
endfunc

function! Test_toggle_time_until_now() abort
    let started = strftime('%Y-%m-%d %H:%M', localtime() - 36 * 60)
    " One minute more if the clock moves on in between
    call assert_match('^0:3[67]$', s:TimeOf('@started(' . started . ')'))
endfunc

function! Test_toggle_time_with_pause() abort
    call assert_equal('1:30', s:TimeOf('@started(2026-12-23 10:00)' .
        \ ' @toggle(2026-12-23 11:00) @toggle(2026-12-23 20:00)' .
        \ ' @toggle(2026-12-23 20:30)'))
endfunc

function! Test_toggle_time_formats() abort
    for [from, to, expected] in [
        \ ['2026-12-23 10:00', '2026-12-23 10:00', 'a bit'],
        \ ['2026-12-23 08:09', '2026-12-23 18:09', '10:00'],
        \ ['2026-12-23 23:50', '2026-12-24 00:05', '0:15'],
        \ ['2026-12-22 10:00', '2026-12-23 10:00', '1 day'],
        \ ['2026-12-20 05:58', '2026-12-23 05:57', '2 days, 23:59'],
        \ ['2026-12-31 23:00', '2027-01-01 01:00', '2:00'],
        \ ['2026-02-28 10:00', '2026-03-01 10:00', '1 day'],
        \ ['2028-02-28 10:00', '2028-03-01 10:00', '2 days'],
        \ ['2026-01-01 00:00', '2027-01-01 00:00', '365 days']
        \ ]
        call assert_equal(expected,
            \ s:TimeOf('@started(' . from . ') @toggle(' . to . ')'), from)
    endfor
endfunc

" The task is still finished, only its time is left out.
function! Test_toggle_invalid_dates() abort
    for tags in [
        \ '@started',
        \ '@started(yesterday)',
        \ '@started(2026-13-01 10:00)',
        \ '@started(2026-12-23 10:00) @toggle(soon)',
        \ '@started(2026-12-23 10:00) @toggle(2026-12-23 09:00)'
        \ ]
        call assert_equal('', s:TimeOf(tags), tags)
        call assert_match('^\t+ .* @done (' . s:date . ')$', getline(1))
    endfor
endfunc

function! Test_toggle_reopen_keeps_other_tags() abort
    call setline(1, "\t+ one @done (2026-12-23 10:00) @lasted(0:10) @high")
    call ToggleTaskDone()
    call assert_equal("\t- one @high", getline(1))
endfunc

function! Test_toggle_leaves_other_lines() abort
    for line in ['Docs:', "\t\tnote", "\t\txylophone", '',
        \ '---- ✄ -----------------------']
        call setline(1, line)
        call ToggleTaskDone()
        call ToggleTaskCancelled()
        call assert_equal(line, getline(1))
    endfor
endfunc

function! Test_toggle_range() abort
    call setline(1, ["\t- one", "\t- two"])
    1,2call ToggleTaskDone()
    call assert_match('^\t+ one @done', getline(1))
    call assert_match('^\t+ two @done', getline(2))
endfunc
