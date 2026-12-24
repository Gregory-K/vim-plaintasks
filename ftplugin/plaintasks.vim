"Vim filetype plugin
" Language: PlainTasks
" Maintainer: Gregory.K
" Credits: David Elentok
" Credits: ArchiveTasks() added by Nik van der Ploeg
" Description: Syntax highlighting for PlainTasks files.
" Version: 0.3.261224-a

" Only do this when not done yet for this buffer
if exists("b:did_ftplugin")
    finish
endif

" helps initial tasks overview
setlocal nowrap

" when pressing enter within a task it creates another task
" setlocal comments+=n:*
setlocal comments=s1:/-,mb:-,ex:-/

" Return the current date as it is written in the tags.
function! s:CurrentDate() abort
    return strftime('%Y-%m-%d %H:%M')
endfunc

" Convert a 'YYYY-MM-DD HH:MM' date to minutes, or -1 if it is not valid.
" Vim's own strptime() is not available on every system.
function! s:DateToMinutes(date) abort
    let parts = matchlist(a:date,
        \ '^\s*\(\d\{4}\)-\(\d\{1,2}\)-\(\d\{1,2}\)' .
        \ '\s\+\(\d\{1,2}\):\(\d\{1,2}\)\s*$')
    if empty(parts)
        return -1
    endif

    let [year, month, day, hour, minute] =
        \ map(parts[1:5], {_, part -> str2nr(part)})
    if month < 1 || month > 12 || day < 1 || day > 31
        \ || hour > 23 || minute > 59
        return -1
    endif

    " Count the days with March as the first month, so that a leap day is
    " the last day of its year
    let year -= month < 3
    let days = 365 * year + year / 4 - year / 100 + year / 400
    let days += (((month + 9) % 12) * 306 + 5) / 10 + day - 1
    return days * 1440 + hour * 60 + minute
endfunc

" Format minutes as in the Sublime Text plugin, e.g. '0:36', '2 days, 23:59'.
function! s:FormatMinutes(minutes) abort
    let days = a:minutes / 1440
    let rest = a:minutes % 1440
    let parts = []
    if days > 0
        call add(parts, days . (days == 1 ? ' day' : ' days'))
    endif
    if rest > 0
        call add(parts, printf('%d:%02d', rest / 60, rest % 60))
    endif
    return empty(parts) ? 'a bit' : join(parts, ', ')
endfunc

" Return the time spent on a task until the 'now' date, without its pauses.
" Return '' if the task has no @started date, or if any date is not valid.
function! s:TimeSpent(line, now) abort
    let started = matchstr(a:line, '\C@started(\zs[^)]*\ze)')
    if started == ''
        return ''
    endif

    " Each @toggle pauses or resumes the task, in turn
    let dates = [started]
    let nth = 1
    let toggle = matchstr(a:line, '\C@toggle(\zs[^)]*\ze)', 0, nth)
    while toggle != ''
        call add(dates, toggle)
        let nth += 1
        let toggle = matchstr(a:line, '\C@toggle(\zs[^)]*\ze)', 0, nth)
    endwhile
    call add(dates, a:now)

    let minutes = map(dates, {_, date -> s:DateToMinutes(date)})
    let total = 0
    " A last date without a pair means that the task was paused
    for i in range(0, len(minutes) - 2, 2)
        let total += minutes[i + 1] - minutes[i]
    endfor

    if index(minutes, -1) >= 0 || total < 0
        echohl WarningMsg
        echo 'Time not calculated, check the @started and @toggle dates'
        echohl None
        return ''
    endif
    return s:FormatMinutes(total)
endfunc

" Finish the task on the current line, or reopen it if already finished.
" Finishing adds the state tag, and the time tag if the task has a start date.
function! s:ToggleFinished(symbol, state_tag, time_tag) abort
    let line = getline('.')
    if line =~# '^\s*' . a:symbol . '\s'
        let line = substitute(line, '^\s*\zs' . a:symbol, '-', '')
        let line = substitute(line,
            \ '\C\s*' . a:state_tag . '\>\%(\s*([^)]*)\)\?', '', '')
        let line = substitute(line, '\C\s*' . a:time_tag . '([^)]*)', '', '')
    elseif line =~# '^\s*-\s'
        let now = s:CurrentDate()
        let time_spent = s:TimeSpent(line, now)
        let line = substitute(line, '^\s*\zs-', a:symbol, '')
        let line = substitute(line, '\s*$', '', '')
        let line .= ' ' . a:state_tag . ' (' . now . ')'
        if time_spent != ''
            let line .= ' ' . a:time_tag . '(' . time_spent . ')'
        endif
    else
        return
    endif
    call setline('.', line)
    normal! _
endfunc

function! ToggleTaskDone()
    call s:ToggleFinished('+', '@done', '@lasted')
endfunc

function! ToggleTaskCancelled()
    call s:ToggleFinished('x', '@cancelled', '@wasted')
endfunc

function! ToggleTask()
    let line = getline('.')
    let indent = matchstr(line, '^\s*')
    if line =~ '^\s*-'
        let trimmed_line = substitute(line, '^\s*-\s*', indent, '')
        call setline('.', trimmed_line)
    else
        exec "normal I- "
    endif
endfunc

" Add a tag with the current date to the open task on the current line,
" e.g. AddTaskTag('started'). Only @toggle can be added more than once.
function! AddTaskTag(name) abort
    let line = getline('.')
    let tag = '@' . a:name
    if line !~# '^\s*-\s'
        return
    elseif a:name !=# 'toggle' && line =~# '\s' . tag . '('
        echo 'The task already has a ' . tag . ' date'
        return
    endif

    let dated_tag = tag . '(' . s:CurrentDate() . ')'
    let bare_tag = '\C\s\zs' . tag . '\ze\%(\s\|$\)'
    if line =~# bare_tag
        let line = substitute(line, bare_tag, dated_tag, '')
    else
        let line = substitute(line, '\s*$', '', '') . ' ' . dated_tag
    endif
    call setline('.', line)
endfunc

function! AddTaskNote()
    let line = getline('.')
    let indent = matchstr(line, '^\s*')
    let add_indent = "\t"  " Add 1 indent level for notes
    call append(line('.'), indent . add_indent)
    " move cursor to the new line and enter insert mode
    normal! j
    startinsert!
endfunction

" Return the date of the @done or @cancelled tag, or '' if there is none.
function! s:TaskDate(line) abort
    return matchstr(a:line, '\C@\%(done\|cancelled\)\s*(\zs[^)]*\ze)')
endfunc

" Return the name of a project line, or '' if the line is not a project.
" Tags may follow the colon, e.g. 'Docs: @high'.
function! s:ProjectName(line) abort
    let first_char = '\%(\w\|[^\x01-\x7F]\)'
    let tags = '\%(@\S\+\%((.\{-})\)\?\s*\)*'
    if a:line !~# '^\s*#\?' . first_char . '.*:\s*' . tags . '$'
        return ''
    endif
    return matchstr(a:line, '^\s*\zs.*\ze:\%(\s\|$\)')
endfunc

" Collect the done and cancelled tasks, each with its notes.
" 'text' holds the lines to archive, 'lnums' the line numbers they come from.
function! s:CollectFinishedTasks(lines) abort
    let tasks = []
    let projects = []
    let task = {}
    let lnum = 0

    for line in a:lines
        let lnum += 1
        let depth = strlen(matchstr(line, '^\s*'))
        let project = s:ProjectName(line)

        if line =~# '^\s*[+x]\s'
            " The task belongs to every open project with a smaller indent
            let parents = filter(copy(projects), {_, p -> p.depth < depth})
            let prefix = join(map(parents, {_, p -> p.name}), ' / ')
            let prefix .= prefix != '' ? ': ' : ''
            let symbol = matchstr(line, '^\s*\zs[+x]')
            let content = substitute(line, '^\s*[+x]\s*', '', '')
            let task = {
                \ 'text': ["\t" . symbol . ' ' . prefix . content],
                \ 'lnums': [lnum],
                \ 'date': s:TaskDate(line)
                \ }
            call add(tasks, task)

        elseif line =~# '^\s*-\s'
            let task = {}

        " A separator closes the projects at its indent or deeper
        elseif line =~# '^\s*---.\{3,5}---\+$'
            call filter(projects, {_, p -> p.depth < depth})
            let task = {}

        " So does a project, before it opens itself
        elseif project != ''
            call filter(projects, {_, p -> p.depth < depth})
            call add(projects, {'name': project, 'depth': depth})
            let task = {}

        " Notes, exactly two tabs
        elseif line =~# '^\s\+\S' && !empty(task)
            call add(task.text, "\t\t" . substitute(line, '^\s*', '', ''))
            call add(task.lnums, lnum)

        else
            let task = {}
        endif
    endfor

    return tasks
endfunc

" Move the done and cancelled tasks, with their notes, to the Archive section.
" The section is sorted by date, newest first.
function! ArchiveTasks() abort
    let orig_line = line('.')
    let orig_col = col('.')

    try
        let lines = getline(1, '$')
        let archive_start = match(lines, '\C^Archive:\s*\%(@.*\)\?$') + 1

        let active_lines = archive_start == 0
            \ ? lines : lines[: archive_start - 1][: -2]
        let tasks = s:CollectFinishedTasks(active_lines)
        if empty(tasks)
            echo 'Nothing to archive'
            return
        endif

        let lines_to_delete = []
        for task in tasks
            call extend(lines_to_delete, task.lnums)
        endfor

        " Create the Archive section
        if archive_start == 0
            call append(line('$'), [
                \ '', '', '---- ✄ -----------------------',
                \ '', '', '## Archive (linear)', '', 'Archive:'
                \ ])
            let archive_start = line('$')
        endif

        " The section ends before the first unindented line that is not a task.
        " Trailing blank lines are left in place.
        let archive_end = archive_start
        for lnum in range(archive_start + 1, line('$'))
            let line = getline(lnum)
            if line =~# '^\s*$'
                continue
            elseif line !~# '^\s' && line !~# '^[+x]\s'
                break
            endif
            let archive_end = lnum
        endfor

        " Gather the archived tasks, each with all the lines below it.
        " Lines above the first task stay on top.
        let top_lines = []
        let task = {}
        for line in getline(archive_start + 1, archive_end)
            if line =~# '^\s*[+x]\s'
                let task = {'text': [line], 'date': s:TaskDate(line)}
                call add(tasks, task)
            elseif empty(task)
                call add(top_lines, line)
            else
                call add(task.text, line)
            endif
        endfor

        " Sort tasks by date (newest first)
        call sort(tasks, {a, b ->
            \ b.date ># a.date ? 1 :
            \ b.date <# a.date ? -1 : 0
            \ })

        let archive_lines = top_lines
        for task in tasks
            call extend(archive_lines, task.text)
        endfor

        " Replace the archive first, the line numbers above it stay valid.
        " Unlike ':delete', deletebufline() ignores closed folds.
        if archive_end > archive_start
            call deletebufline('%', archive_start + 1, archive_end)
        endif
        call append(archive_start, archive_lines)
        for lnum in reverse(copy(lines_to_delete))
            call deletebufline('%', lnum)
        endfor

        " Keep the cursor on its line
        let orig_line -= len(filter(lines_to_delete, {_, l -> l < orig_line}))

    catch
        echohl ErrorMsg
        echom 'Error in ArchiveTasks: ' . v:exception
        echohl None
    finally
        call cursor(orig_line, orig_col)
    endtry
endfunc

function! TaskSeparator()
    let line = getline('.')
    if line =~ "^-*$"
      return "---- ✄ -----------------------"
    else
      return "--"
    end
endfunc
