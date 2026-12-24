" Tests for ArchiveTasks()
" Language: PlainTasks
" Maintainer: Gregory.K
" Description: Run them with test/run.vim.

scriptencoding utf-8

" Archive the given lines and return the resulting buffer.
function! s:Archive(lines) abort
    call setline(1, a:lines)
    call ArchiveTasks()
    return getline(1, '$')
endfunc

function! Test_archive_creates_section() abort
    call assert_equal([
        \ 'Docs:',
        \ '', '', '---- ✄ -----------------------',
        \ '', '', '## Archive (linear)', '', 'Archive:',
        \ "\t+ Docs: one @done (2026-12-23 10:00)"
        \ ], s:Archive([
        \ 'Docs:',
        \ "\t+ one @done (2026-12-23 10:00)"
        \ ]))
endfunc

function! Test_archive_nothing_to_archive() abort
    let lines = ['Docs:', "\t- open", "\t\tnote"]
    call assert_equal(lines, s:Archive(lines))
endfunc

function! Test_archive_project_names() abort
    for name in ['DOCS', 'Docs', 'EVAL_0.3.261223-a', 'Two words', 'Έργο']
        %delete _
        call assert_equal([
            \ name . ':', 'Archive:',
            \ "\t+ " . name . ': one @done (2026-12-23 10:00)'
            \ ], s:Archive([
            \ name . ':',
            \ "\t+ one @done (2026-12-23 10:00)",
            \ 'Archive:'
            \ ]))
    endfor
endfunc

function! Test_archive_project_with_tags() abort
    call assert_equal([
        \ 'Docs: @high @created(2026-12-17 19:25)', 'Archive:',
        \ "\t+ Docs: one @done (2026-12-23 10:00)"
        \ ], s:Archive([
        \ 'Docs: @high @created(2026-12-17 19:25)',
        \ "\t+ one @done (2026-12-23 10:00)",
        \ 'Archive:'
        \ ]))
endfunc

" Blank lines and headings do not close a project, a separator does.
function! Test_archive_nested_projects() abort
    call assert_equal([
        \ 'A:', "\tB:", '', "\t\tC:", '## Heading',
        \ '---- ✄ -----------------------',
        \ 'Archive:',
        \ "\t+ A / B / C: four @done (2026-12-23 14:00)",
        \ "\tx A / B: three @cancelled (2026-12-23 13:00)",
        \ "\t+ A: two @done (2026-12-23 12:00)",
        \ "\t+ one @done (2026-12-23 11:00)"
        \ ], s:Archive([
        \ 'A:', "\tB:", '', "\t\tC:",
        \ "\t\t\t+ four @done (2026-12-23 14:00)",
        \ "\t\tx three @cancelled (2026-12-23 13:00)",
        \ '## Heading',
        \ "\t+ two @done (2026-12-23 12:00)",
        \ '---- ✄ -----------------------',
        \ "\t+ one @done (2026-12-23 11:00)",
        \ 'Archive:'
        \ ]))
endfunc

function! Test_archive_notes() abort
    call assert_equal([
        \ 'Docs:', "\t- open", "\t\topen note", 'Archive:',
        \ "\t+ Docs: one @done (2026-12-23 10:00)",
        \ "\t\tOptions: some text",
        \ "\t\t-p, a flag",
        \ "\t\tdeeper note"
        \ ], s:Archive([
        \ 'Docs:',
        \ "\t+ one @done (2026-12-23 10:00)",
        \ "\t\tOptions: some text",
        \ "\t\t-p, a flag",
        \ "\t\t\tdeeper note",
        \ "\t- open", "\t\topen note", 'Archive:'
        \ ]))
endfunc

" A line that ends with a colon is a project, as in the Sublime Text plugin.
function! Test_archive_note_with_bare_colon_stays() abort
    call assert_equal([
        \ 'Docs:', "\t\tOptions:", "\t\tbelow", 'Archive:',
        \ "\t+ Docs: one @done (2026-12-23 10:00)"
        \ ], s:Archive([
        \ 'Docs:',
        \ "\t+ one @done (2026-12-23 10:00)",
        \ "\t\tOptions:", "\t\tbelow", 'Archive:'
        \ ]))
endfunc

function! Test_archive_sorts_with_existing_entries() abort
    call assert_equal([
        \ 'Docs:', 'Archive:',
        \ "\t+ newest @done (2026-12-24 10:00)",
        \ "\t\tnote", "\t\t- pending",
        \ "\t+ Docs: one @done (2026-12-23 10:00) @lasted(0:10)",
        \ "\tx oldest @cancelled (2026-12-01 10:00)"
        \ ], s:Archive([
        \ 'Docs:',
        \ "\t+ one @done (2026-12-23 10:00) @lasted(0:10)",
        \ 'Archive:',
        \ "\tx oldest @cancelled (2026-12-01 10:00)",
        \ "\t+ newest @done (2026-12-24 10:00)",
        \ "\t\tnote", "\t\t- pending"
        \ ]))
endfunc

function! Test_archive_keeps_content_after_archive() abort
    let after = ['', '## Later', '', 'plain text', 'Ideas:',
        \ "\t- pending", "\t+ later @done (2026-12-24 10:00)"]
    call assert_equal([
        \ 'Docs:', 'Archive:',
        \ "\t+ Docs: one @done (2026-12-23 10:00)",
        \ "\t+ old @done (2026-12-01 10:00)"
        \ ] + after, s:Archive([
        \ 'Docs:',
        \ "\t+ one @done (2026-12-23 10:00)",
        \ 'Archive:',
        \ "\t+ old @done (2026-12-01 10:00)"
        \ ] + after))
endfunc

function! Test_archive_second_run_changes_nothing() abort
    let lines = s:Archive([
        \ 'Docs:',
        \ "\t+ one @done (2026-12-23 10:00)", "\t\tnote",
        \ "\t- open"
        \ ])
    call ArchiveTasks()
    call assert_equal(lines, getline(1, '$'))
endfunc

function! Test_archive_with_closed_folds() abort
    call setline(1, [
        \ 'Docs:',
        \ "\t+ one @done (2026-12-23 10:00)",
        \ "\t- open", "\t\tnote", 'Archive:'
        \ ])
    setlocal foldmethod=indent foldlevel=0
    call assert_equal(2, foldclosed(4))
    call ArchiveTasks()
    call assert_equal([
        \ 'Docs:', "\t- open", "\t\tnote", 'Archive:',
        \ "\t+ Docs: one @done (2026-12-23 10:00)"
        \ ], getline(1, '$'))
endfunc

function! Test_archive_keeps_cursor_and_register() abort
    call setline(1, [
        \ 'Docs:',
        \ "\t+ one @done (2026-12-23 10:00)", "\t\tnote",
        \ "\t- open", 'Archive:'
        \ ])
    call cursor(4, 3)
    let @" = 'yanked'
    call ArchiveTasks()
    call assert_equal("\t- open", getline('.'))
    call assert_equal(3, col('.'))
    call assert_equal('yanked', @")
endfunc

function! Test_archive_with_ignorecase() abort
    let save_ignorecase = &ignorecase
    set ignorecase
    try
        call assert_equal([
            \ 'archive:', 'Archive:',
            \ "\t+ archive: one @done (2026-12-23 10:00)"
            \ ], s:Archive([
            \ 'archive:',
            \ "\t+ one @done (2026-12-23 10:00)",
            \ 'Archive:'
            \ ]))
    finally
        let &ignorecase = save_ignorecase
    endtry
endfunc
