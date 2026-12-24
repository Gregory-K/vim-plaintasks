" Tests for AddTaskTag()
" Language: PlainTasks
" Maintainer: Gregory.K
" Description: Run them with test/run.vim.

scriptencoding utf-8

let s:date = '(\d\{4}-\d\d-\d\d \d\d:\d\d)'

function! Test_tag_is_added_at_the_end() abort
    for tag in ['started', 'toggle', 'created']
        call setline(1, "\t- one @high  ")
        call AddTaskTag(tag)
        call assert_match('^\t- one @high @' . tag . s:date . '$', getline(1))
    endfor
endfunc

function! Test_tag_only_toggle_repeats() abort
    call setline(1, "\t- one")
    call AddTaskTag('started')
    let line = getline(1)
    call AddTaskTag('started')
    call assert_equal(line, getline(1))

    call AddTaskTag('toggle')
    call AddTaskTag('toggle')
    call assert_match('^\t- one @started' . s:date . ' @toggle' . s:date .
        \ ' @toggle' . s:date . '$', getline(1))
endfunc

" A tag without a date does not count, the user may have typed it.
function! Test_tag_without_date_gets_one() abort
    call setline(1, "\t- one @started @high")
    call AddTaskTag('started')
    call assert_match('^\t- one @started' . s:date . ' @high$', getline(1))
endfunc

function! Test_tag_leaves_other_lines() abort
    for line in ['Docs:', "\t\tnote", '', "\t+ done @done (2026-12-23 10:00)",
        \ "\tx cancelled @cancelled (2026-12-23 10:00)",
        \ '---- ✄ -----------------------']
        call setline(1, line)
        call AddTaskTag('started')
        call assert_equal(line, getline(1))
    endfor
endfunc

function! Test_tag_range() abort
    call setline(1, ["\t- one", "\t\tnote", "\t- two"])
    1,3call AddTaskTag('created')
    call assert_match('^\t- one @created' . s:date . '$', getline(1))
    call assert_equal("\t\tnote", getline(2))
    call assert_match('^\t- two @created' . s:date . '$', getline(3))
endfunc

function! Test_tag_keeps_cursor() abort
    call setline(1, "\t- one")
    call cursor(1, 4)
    call AddTaskTag('started')
    call assert_equal(4, col('.'))
endfunc

" The dates written here are the ones the time tags are calculated from.
function! Test_tag_dates_are_used_for_the_time() abort
    call setline(1, "\t- one")
    call AddTaskTag('started')
    call AddTaskTag('toggle')
    call ToggleTaskDone()
    " One minute if the clock moves on in between
    call assert_match(' @lasted(\%(a bit\|0:01\))$', getline(1))
endfunc
