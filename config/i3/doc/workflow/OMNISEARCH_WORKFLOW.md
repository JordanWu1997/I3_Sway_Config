# Omnisearch workflow

This documents the current behavior of `i3_rofi_omnisearch.sh`, `i3_pdf_menu.sh`, and `i3_pdf_search.py`. The SVG diagrams can be opened and zoomed directly:

- [Complete menu map](OMNISEARCH_OVERVIEW.svg)
- [File and text search flow](OMNISEARCH_SEARCH.svg)
- [PDF search flow](OMNISEARCH_PDF.svg)

## 1. Complete menu map

![Complete menu map](OMNISEARCH_OVERVIEW.svg)

[Editable diagram source](OMNISEARCH_OVERVIEW.dot)

The Search root remains one flat, searchable list. Its first rows
cover **Find** (files by name, text in files including PDFs and Markdown), **Search
activity**, **Resume last review**, **Open** (apps, recent files, bookmarks, history), **Browse**
(notifications), **Go to** (windows, workspaces, marks), and **Connect** (SSH).
Tools, keyboard help, and maintenance follow below. Type any part of a row to
filter it; each row includes a short description of what happens next. Use
Up/Down and Enter to open it. Escape closes the root menu. In a
submenu, Escape goes back one step and Alt+B returns to Search. The root uses
one column and requires Enter even when filtering leaves one row. Menu routing
uses stable action IDs, so changing a label does not change its destination.

## 2. File and text search

![File and text search](OMNISEARCH_SEARCH.svg)

[Editable diagram source](OMNISEARCH_SEARCH.dot)

**Files by name** and **Text in files** use the same pipeline: choose a
location, choose file types, choose text matching when searching contents,
enter a filename fragment or text terms, then
review matching files. Types include All, Markdown, PDF, Markdown plus plain
text, or a custom comma-separated list such as `md,pdf`. Filename matching
checks basenames; exact text matching uses `rg` for ordinary files and `pdftotext`
for PDFs. Each file appears once, even if several lines match. Markdown notes
are included through the `md` type filter. Text search includes ignored files
by default so `~/Documents/KNOWLEDGE_BASE/diary` is searchable despite its
repository's `/diary` ignore rule. Alt+D toggles hidden paths and Alt+I toggles
ignored paths in the location chooser or result list. Alt+H keeps its Rofi
row-left binding.

### Text matching

The matching picker has four choices: **Exact · ALL (AND)**,
**Exact · ANY (OR)**, **Fuzzy · ALL (AND)**, and
**Fuzzy · ANY (OR)**. The default is Exact + ALL. Separate terms with
semicolons; prefix an excluded term with `!`. For example,
`climate ; policy ; !draft` under ALL returns files containing both positive
phrases and no `draft`; under ANY it returns files containing either positive
phrase and no `draft`. A query containing only `!draft` lists files that do
not contain it. Use `\;` to search for a literal semicolon and `\!` to search
for a leading exclamation mark. NOT applies to the whole file in both modes. Exact means a
contiguous literal phrase, with uppercase letters making that term case
sensitive. Fuzzy works on words, ignores case, allows a small typo in a word
(one edit for 4–7 letters, two for 8+), and allows up to two intervening words
between query words. Short words of at most three letters must match exactly.
NOT terms remain exact literals even in Fuzzy mode, so a near spelling does
not silently exclude a file.
The query and matching choice are remembered; an invalid term list stays at
the query prompt with an error.

The detached worker (`--search-worker`) writes file records and display rows
to `~/.cache/rofi-omnisearch/search/`. Rofi reads a fixed snapshot, while the
worker can append more files in the background. A quick search opens results
directly; after about 1.5 seconds, a longer search closes Omnisearch, releases
focus, and notifies when finished. Search activity can open a partial snapshot
and later reopen the completed results. Finished searches report PDFs whose
text could not be extracted. Invalid locations stay in the chooser
with an error message.

In the shared result list, Shift+Enter marks multiple files and Enter builds
an ordered review queue from the selection. Alt+P previews the selected file;
Alt+A opens file actions; Alt+R resumes a paused queue. Review offers Rofi
line-by-line text, terminal Vim/Neovim, the default application, and installed
PDF viewers (Sioyek, Okular, Evince). Rofi closes before a viewer starts. With
Dunst actions, the reader keeps focus until **Next file**, **Review this file
again**, or **Pause review** is chosen from the notification. Ctrl+Alt+Shift+Space
activates the first action, **Next file**, from normal i3 mode. The review menu
also offers Next, Previous, Pause, and Finish. If Dunst actions are unavailable,
the queue pauses. **Search → Resume last review** continues the newest saved
file or PDF queue directly. Search activity → results → Alt+R still resumes a
specific file queue.
When a file queue is resumed from Search, its review menu opens at the saved
file. Escape or Finish returns to Search; resuming from a results list returns
to that list.

**Search activity** lists running tasks first, followed by recent file/text
results and saved PDF searches. Enter opens the current result snapshot; Alt+C
cancels the selected running task. The list preserves its filter and selected
row after returning from results. Closing a result list does not stop its
worker; the footer says so while it is running. Finished file/text searches
are pruned automatically: older than 7 days, beyond the newest 10, or past a
200 MiB total (the newest finished search is always kept). Cache Cleanup also
lists them, with running ones protected.

Escape from a new Files or Text result list returns to the query; from a
resumed result list it returns to Search activity. Recent Files stores up to
100 unique opened paths. Search remembers its last query, types, and location.
After a result action, its filter and selected file are restored, including
when resumed through Search activity. Review position is saved per search.
Ordinary text previews show the match-centered ±10, ±1000, and full-file
levels for text searches; filename results show the first 1000 lines and then
the full file. PDF previews extract text and start near the matched line;
Sioyek opens at the first matched page. Binary files need an external app.

## 3. PDF search and review

![PDF search and review](OMNISEARCH_PDF.svg)

[Editable diagram source](OMNISEARCH_PDF.dot)

The separate PDF flow remains available from PDF utilities and the direct
PDF commands used by `i3_file_operator.sh`. The main **Text in files** entry now includes PDF contents,
file-level Boolean matching, typo-tolerant fuzzy matching, and the shared
review queue. Keep PDF utilities for **page excerpts and page-specific
navigation**, **regex search**, **saved-scan refresh**, **opening a PDF from a
clipboard path**, and **opening all matching PDFs**. Use **Files by name → PDF**
for filename discovery; the direct `--pdf-open` command still offers its older
filename picker for existing callers. Running scans and their
results are already in Search activity, so the PDF utilities menu does not
repeat that list. PDF searches use a cache key so the same search can be reattached or reopened.
Running and saved PDF searches also appear in Search activity. Closing a PDF
results list does not cancel its scan. Escape returns to the previous setup or
task list. The explicit cancel commands stop scans. PDF utilities offers a new
page-aware search, saved-search refresh, opening a clipboard PDF path, and
cancellation.

PDF results have two reading loops:

- **Open one, then results:** Enter opens the selected PDF at its matched page;
  the PDF result list remains available for another opening.
- **Open, read, then Rofi:** mark PDFs with Shift+Enter, then choose **Review
  selected PDFs** from Alt+A (or choose **Review all matching PDFs**). The
  first PDF opens immediately. When ready, Ctrl+Alt+Shift+Space activates the
  review notification and shows Rofi controls to review the next PDF, close
  the current window and continue, reopen it, pause, or finish. The queue
  position and exact PDF file queue are saved. **Search → Resume last review**
  reopens the newest saved queue at its current PDF. A paused queue can also
  resume from the saved scan's Review action. If notification actions are
  unavailable, the review pauses while the viewer retains focus.
  PDF queues saved before the Resume last review entry was added need to be
  reopened from their saved scan once; that writes the queue details used by
  direct resume.

### Direct PDF commands

`--keybindings` (Super+Shift+/) shows the Keybindings menu first, then continues to Search. Any other argument goes to the PDF helper before the Search menu is shown. `--pdf-search` offers running tasks or a new search; `--pdf-attach` lists running tasks; `--pdf-view` opens saved searches; `--pdf-open` opens a PDF by name or clipboard path; and `--pdf-cancel` stops scans. The default and directory variants start searches directly, while the `-all` variants wait and open matching PDFs. `--pdf-search-compat` preserves the older caller interface. Alt+B from a PDF menu opens Search even when launched with an argument; Escape at the first screen of a direct PDF command closes that command.

## 4. Remaining menu paths

| Mode | Flow |
| --- | --- |
| Apps | Hand control to Rofi's application launcher (`drun`). |
| Notifications | Browse every logged notification in a full-screen Rofi list, newest first; Enter opens the complete summary and body as scrollable text rows. The same menu offers logger enable/disable, including Alt+E and Alt+D. |
| Calculator | Enter a Python-style math expression such as `2*(3+4)`, `2**8`, `sqrt(9)`, or `sin(pi/2)` → copy the result or edit the expression. |
| Translate | Enter text → choose Chinese or English → run `trans` → copy, edit, or translate again; errors return to editing. |
| Clipboard | Read Parcellite history → choose an entry → copy it to the clipboard and primary selection. This is Parcellite's history, not a system-wide clipboard list. |
| Windows | Choose an open i3 window → focus it. |
| Workspaces | Choose from the same workspace name list and theme used by the workspace operator, then focus the workspace. |
| Marks | List i3 marks with window titles → focus the selected container ID. |
| SSH | Read non-wildcard hosts from SSH config → choose hosts → connect or copy their names. |
| Keybindings | Choose the Shortcut guide or All keybindings (read-only list generated from the i3 config files). Also opened directly with Super+Shift+/ (`--keybindings`); Escape there continues to Search. |
| Kill | Choose one or more PIDs → select SIGTERM, SIGKILL, or Cancel. |
| Search activity | List running file/text and PDF tasks first, then recent file/text and saved PDF results → open a snapshot or Alt+C to cancel a running task. |
| Cancel | Stop tracked file/text workers and PDF scans; report how many were stopped. |
| Cache Cleanup | Show saved PDF searches, review positions, recent files, remembered inputs (including text match mode), and older cache files. Rofi's Shift+Enter marks several entries; Enter reviews the selection; confirm to delete. Running searches stay protected. |

## Navigation and state at a glance

| Screen | Enter | Alt+B (global) | Esc (local) |
| --- | --- | --- | --- |
| Search | Open selected mode | — | Close omnisearch |
| Files / Text results started here | Build review queue | Return to Search (worker keeps running) | Return to query (worker keeps running) |
| Text matching setup | Choose exact/fuzzy and ALL/ANY | Return to Search | Return to file types |
| Files / Text results opened from activity | Build review queue | Return to Search (worker keeps running) | Return to Search activity (worker keeps running) |
| Review queue | Open selected tool or advance | Return to Search (queue saved) | Return to results (queue saved) |
| Search activity | Open selected results | Return to Search | Return to Search |
| Resume last review | Continue the newest saved file/PDF queue directly | Return to Search | Return to Search |
| Filename / Recent Files text preview | First 1000 → full file → results | Return to Search | Full file → first 1000 → results |
| Recent Files, History, Bookmarks | Open selection | Return to Search | Return to Search |
| PDF setup (query → location → match type) | Continue to next step | Return to Search | Return to previous setup step; query returns to Search |
| PDF results and PDF pages | Open PDF or page | Return to Search; scan continues | Return to match type or task list; pages return to results |
| PDF text preview | Expand from 1000 lines to full text | Return to Search | Full text → 1000 lines → action menu |
| Running and saved PDF lists, PDF Tools | Open selected task or tool | Return to Search | Return to parent PDF menu; PDF Tools returns to Search |
| Cache Cleanup | Review selected entries, then confirm deletion | Return to Search | Confirmation → cache list; cache list → Search |
| Calculator and Translate | Evaluate or continue | Return to Search | Return to previous input or selection; first input returns to Search |
| Action dialogs and other selectors | Apply selected action | Return to Search | Return to the list or menu that opened the dialog |

Alt+B works from Omnisearch's menus; Escape at Search closes Omnisearch. Alt+P previews and Alt+A opens actions where shown. Alt+D and Alt+I change the file/text search scope. Alt+H retains its Rofi-configured action. Ctrl+Left still moves backward one word in menus that use Alt+B. A background PDF scan continues after either navigation key; the explicit Cancel actions stop it.
