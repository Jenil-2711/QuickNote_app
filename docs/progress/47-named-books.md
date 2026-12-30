# 47. Named books

**Kind:** Feature

## Goal
The books on the shelf were only decoration. They should remind you of what you want to read.

## How it works
- Click a book and type. Titles from a list of 1,000 known books appear while you type, or you use your own title.
- Mark it as **want to read**, **reading** (a red ribbon) or **finished** (a gold seal). The title stands on the spine; point at the book to read a long one in full.

## Design choices
- The list was put together by the author and is a plain text file (`Resources/book_titles.txt`), one title on each line, so adding a book is easy.
- Capitals, accents and punctuation do not matter: "hitchhikers" finds "The Hitchhiker's Guide to the Galaxy". Titles that begin with what you typed come first, with or without "The".
- Your own titles are tidied up and at most 60 characters long. There is no filter for words: the titles stay on your Mac and only you see them.
- The shelf has seven wider books instead of nine thin ones, so that titles can be read.

## How it was checked
Unit tests cover finding titles, tidying your own, and saved shelves that do not match this version. A painting test checks that a title appears on its own book only.

## What was learned
A decoration that is already there is a good place for a reminder: it takes no room and asks for nothing.
