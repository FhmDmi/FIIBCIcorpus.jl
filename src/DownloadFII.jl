module DownloadFII

# Module REPL text colors
const titleFont     = "\x1b[95m"
const separatorFont = "\x1b[35m"
const defaultFont   = "\x1b[0m"
const greyFont      = "\x1b[90m"

# code for the GUI to download the FII BCI Corpus (called by `downloadDB`)
include(joinpath("GUIs", "downloadDB", "DB_download_interface.jl"))

export
    downloadDB,
    registerCorpus, # from GUIs\downloadDB\db_catalog.jl
    dirCorpus   # from GUIs\downloadDB\db_catalog.jl


"""
```julia

(1)
function downloadDB(; nDownloads::Int = 4, browser::Bool = false)

(2)
function downloadDB(url::String, dest::String = homedir(); nDownloads::Int = 4)

(3)
function downloadDB(urls::Vector{String}, dest::String = homedir(); nDownloads::Int = 4)
```
(1) **Interactive GUI mode**

Open an interactive GUI to select and download databases from the FII BCI Corpus.

!!! warning "Make sure you have enough space on disk"
    The size of the corpus on disk is **36.6 GB** for MI and **14.2 GB** for P300.

The GUI will open in the primary HTML display found in the Julia display stack, which typically
is VS Code if you use it or the default web-browser. If you don't see it, use `downloadDB(browser = true)`
to open it in the default web-browser. It looks like this:

![Figure GUI_downloadDB](assets/GUI_downloadDB.png)

Once a BCI paradigm is chosen (MI or P300), the following inclusion criteria can be enforced:
- the minimum number of trials per class
- the motor imagery classes (for MI paradigm only, as all P300 databases have the same classes)

The table on the right lists the available databases given the current inclusion criteria, with
the size of their ZIP archive (read from the latest version of the Zenodo records, if reachable) and their status in the destination folder
(✓ if already present). The check box at the beginning of each row selects the databases to be downloaded
(all by default); the number and the total size of the selected databases are displayed above the table.

The databases are downloaded in subfolder *MI* or *P300* of the corpus folder displayed in the GUI. This is the registered
folder of the corpus, if any (see [`registerCorpus`](@ref)), otherwise folder *FII_BCI_Corpus* created in the *homedir*
(e.g., `C:\\Users\\Name\\FII_BCI_Corpus` on Windows).
Each database is extracted in a folder named `Database-Subset`, e.g., `Cho2017-None` (a database without subset),
`BNCI2014002-Train` or `Cattan2019-Personal Computer (PC)`. The licenses of the databases are always downloaded
with them, in subfolder *licenses* of the paradigm folder.

The **Choose path** button invokes a folder selection window to choose where the corpus is to be downloaded:
either an existing corpus folder, or any other folder, wherein folder *FII_BCI_Corpus* is created.

At the end of the download, the corpus folder is registered, so that [`dirCorpus`](@ref) and
[`selectDB`](@ref FIIBCIcorpus.Database.selectDB) find it in all Julia sessions, wherever it is.

!!! warning "Folder selection window"
    The folder selection window may open minimized. Check the task bar if you don't see it.

If the **Overwrite existing data** check box is not checked (default), the databases will be downloaded only if a folder with the same name
does not exist already, or if a new version of the database is available (see below). If this box is checked,
the folders of the selected databases (only) are removed and downloaded again.

**Versions of the corpus**

New versions of the corpus are published on Zenodo when databases are corrected or added.
Each time databases are downloaded, the version of their ZIP archive (Zenodo record version, publication date and MD5 checksum)
is recorded in file *corpus_version.json* of the paradigm folder (e.g., `FII_BCI_Corpus/MI/corpus_version.json`).
The GUI compares it with the latest version on Zenodo: the status of the databases that have changed since they were downloaded
is *⚠️ new version*, and they are replaced when they are selected and **Download Now** is pressed, even if
**Overwrite existing data** is not checked. Since the comparison is made database by database, only the databases that have changed are downloaded again.
The licenses are updated in the same way.

The databases downloaded with a version of **FIIBCIcorpus** earlier than 0.1.3 have no recorded version (status *✓ (version unknown)*):
download them again with **Overwrite existing data** checked to record their version.
[`selectDB`](@ref FIIBCIcorpus.Database.selectDB) also warns about the selected databases with a new or unknown version,
once per Julia session.

!!! warning "Corpus downloaded before December 2026"
    The databases have been renamed in the version of the corpus published in December 2026
    (e.g., `Cho2017` → `Cho2017-None`, `Cattan-PC` → `Cattan2019-Personal Computer (PC)`).
    The folders of the previous versions are signaled by the GUI and ignored by
    [`selectDB`](@ref FIIBCIcorpus.Database.selectDB). Downloading the databases again with **Overwrite existing data**
    checked is strongly recommended: the folders of the previous version of the selected databases are then removed as well.

As soon as the **Download Now** button is pressed, the GUI automatically downloads the databases, extracts their contents, and removes the ZIP archives.
The download runs in the background: the GUI stays responsive and the button is disabled until the download has ended.

Up to `nDownloads` databases are downloaded at the same time, while their extraction runs in parallel on the threads
available to Julia — see `Threads.nthreads()`. To use several threads, start Julia with, e.g., `julia -t auto`,
or set *Julia: Num Threads* in the settings of the VS Code Julia extension.

If the connection is interrupted during the download of a database (this may happen with large databases when
several are downloaded at the same time), the download is resumed where it stopped, up to five times.
If the download or the extraction of a database fails nevertheless, its partial ZIP archive and folder are removed,
so that it is downloaded again next time, and the other databases are downloaded anyway.

The progress of each database and of the whole download is displayed in the GUI.
A progress indicator is also displayed in the REPL throughout the download and extraction process and a notification
is printed when the download has ended.

!!! warning "Paradigms"
    The databases pertaining to the MI and P300 paradigm must be downloaded separately.

!!! tip "Using the FII BCI Corpus"
    Once the corpus is downloaded with the GUI, **FIIBCIcorpus** finds it automatically. Therefore, omitting the argument `corpusdir` while using function
    [`selectDB`](@ref FIIBCIcorpus.Database.selectDB)
    will automatically point to the FII BCI corpus. Since the path of the corpus is written in the *homedir*,
    there is no need to download the corpus again after updating Julia or the package. If you have downloaded the corpus manually
    or moved its folder, use [`registerCorpus`](@ref).

(2) **Direct download of a single [Zenodo](https://zenodo.org/) record**

Argument `url` must point to a Zenodo record page (e.g. "https://zenodo.org/records/17305329" for the latest version of
the MI databases, "https://zenodo.org/records/17250465" for the P300 databases).

All ZIP archives of the record are downloaded and extracted into folder `dest` (the *homedir* by default),
as in the GUI: each database is extracted in its own folder, the ZIP archives are removed, the databases
whose folder exists already in `dest` are skipped and up to `nDownloads` databases are downloaded at the same time.
The version of the downloaded archives is recorded in file *corpus_version.json* of folder `dest`.
The other files of the record (e.g., documentation) are not downloaded. The archive *licenses.zip* of the record
is extracted in folder *licenses*. Folder `dest` is not registered as the corpus folder: to use it as such,
download each record in subfolder *MI* or *P300* of the same folder, then pass this folder to [`registerCorpus`](@ref).

A progress indicator is displayed in the REPL throughout the download and extraction process.

(3) **Direct download of several Zenodo records**

This is the same as (2), but for a vector of Zenodo record URLs.

!!! warning "Time out"
    A time out of three hours is enforced for the download of each database. If your connection requires more than that
    for a large database, consider downloading and unzipping such a database from Zenodo.

**See Also** [`registerCorpus`](@ref), [`dirCorpus`](@ref)

**Examples**
```julia
using FIIBCIcorpus

downloadDB() # run the GUI

downloadDB(browser = true) # run the GUI in the default web-browser

downloadDB("https://zenodo.org/records/17305329")

downloadDB(["url1", "url2"], "/path/to/folder")
```
"""
function downloadDB(; nDownloads::Int = 4, browser::Bool = false)
    app = _downloadDB(; nDownloads)
    @info "Opening the GUI to download the FII BCI Corpus." * (browser ? "" : " If you don't see it, run `downloadDB(browser = true)`.")
    # displayed here, so that the GUI is shown also if the line ends with a semicolon or in a script or function
    browser ? display(Bonito.HTTPServer.BrowserDisplay(), app) : display(app)
    return nothing
end


# `homedir()` is evaluated at call time, not at precompilation time
function downloadDB(url::String, dest::String = homedir(); nDownloads::Int = 4)
    _downloadDB(url, dest; nDownloads)
end


function downloadDB(urls::Vector{String}, dest::String = homedir(); nDownloads::Int = 4)
    _downloadDB(urls, dest; nDownloads)
end


end # module
