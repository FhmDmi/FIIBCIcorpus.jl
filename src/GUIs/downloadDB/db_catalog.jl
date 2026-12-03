using Downloads

# Metadata describing each database in the corpus (type, classes, etc.).
# The name is `Database-Subset` (`Database-None` without subset): it is the name of the zip archive on Zenodo
# (plus ".zip") and of the database folder. `oldName` is the name used by the versions of the corpus
# published before December 2026, kept to detect the folders downloaded from them.
struct DBMeta
    name :: String
    paradigm :: Symbol
    classes :: Union{Vector{String}, Nothing} 
    minTrials :: Union{Int, Nothing} 
    oldName :: String
end

# Name of the corpus folder. Its default location is the homedir (as `~/mne_data` for MOABB),
# so that it does not depend on the Julia or package installation.
const CORPUS_DIR = "FII_BCI_Corpus"

# Zenodo API URLs of the latest version of the MI and P300 records, given by their concept records
# (DOI 10.5281/zenodo.17305329 and 10.5281/zenodo.17250465). `/versions/latest` is the endpoint documented
# by Zenodo for this; it redirects to the latest published version, so that a new version is used without
# changing the package. The download URLs are read from that version at run time,
# since `<concept record>/files/...` does not exist.
const MI_RECORD = "https://zenodo.org/api/records/17305329/versions/latest"
const P300_RECORD = "https://zenodo.org/api/records/17250465/versions/latest"

# Each record also holds `licenses.zip`, extracted in folder `licenses` next to the databases of the paradigm.
const LICENSES = "licenses"

# Available MI and P300 class labels in the corpus.
const MI_CLASSES = ["left_hand", "right_hand", "feet", "rest", "both_hands", "tongue"] # order of the standardized labels of `Eegle.readNY`
const P300_CLASSES = ["target", "nontarget"]

const _P300 = ["target", "nontarget"]

# Complete catalog of MI / P300 databases with their properties.
const DB_CATALOG = [
    # ==== MOTOR IMAGERY DATABASES ====
    DBMeta("AlexMI-None", :MI, ["right_hand", "feet", "rest"], 20, "AlexMI"),
    DBMeta("BNCI2014001-None", :MI, ["left_hand", "right_hand", "feet", "tongue"], 72, "BNCI2014001"),
    DBMeta("BNCI2014002-Train", :MI, ["right_hand", "feet"], 50, "BNCI2014002-Train"),
    DBMeta("BNCI2014002-Test", :MI, ["right_hand", "feet"], 30, "BNCI2014002-Test"),
    DBMeta("BNCI2014004-Train", :MI, ["left_hand", "right_hand"], 60, "BNCI2014004-Train"),
    DBMeta("BNCI2014004-Test", :MI, ["left_hand", "right_hand"], 60, "BNCI2014004-Test"),
    DBMeta("BNCI2015001-None", :MI, ["right_hand", "feet"], 100, "BNCI2015001"),
    DBMeta("Cho2017-None", :MI, ["left_hand", "right_hand"], 100, "Cho2017"),
    DBMeta("GrosseWentrup2009-None", :MI, ["left_hand", "right_hand"], 150, "GrosseWentrup2009"),
    DBMeta("Lee2019_MI-Train", :MI, ["left_hand", "right_hand"], 50, "Lee2019MI"),
    DBMeta("PhysionetMI-Task 2", :MI, ["left_hand", "right_hand", "rest"], 21, "PhysionetMI-T2"),
    DBMeta("PhysionetMI-Task 4", :MI, ["both_hands", "feet", "rest"], 18, "PhysionetMI-T4"),
    DBMeta("Schirrmeister2017-None", :MI, ["left_hand", "right_hand", "feet", "rest"], 120, "Schirrmeister2017"),
    DBMeta("Shin2017A-None", :MI, ["left_hand", "right_hand"], 10, "Shin2017A"),
    DBMeta("SPSM2025-None", :MI, ["left_hand", "right_hand", "rest"], 45, "SPSM2025"),
    DBMeta("Weibo2014-None", :MI, ["left_hand", "right_hand", "both_hands", "feet", "rest"], 70, "Weibo2014"),
    DBMeta("Zhou2016-None", :MI, ["left_hand", "right_hand", "feet"], 45, "Zhou2016"),

    # ==== P300 DATABASES ====
    DBMeta("bi2012-Training", :P300, _P300, 126, "bi2012-T"),
    DBMeta("bi2012-Online", :P300, _P300, 49, "bi2012-O"),
    DBMeta("bi2013a-Non Adaptative - Training", :P300, _P300, 80, "bi2013a-NAT"),
    DBMeta("bi2013a-Non Adaptative - Online", :P300, _P300, 26, "bi2013a-NAO"),
    DBMeta("bi2013a-Adaptative - Training", :P300, _P300, 80, "bi2013a-AT"),
    DBMeta("bi2013a-Adaptative - Online", :P300, _P300, 24, "bi2013a-AO"),
    DBMeta("bi2014a-None", :P300, _P300, 74, "bi2014a"),
    DBMeta("bi2014b-Solo", :P300, _P300, 24, "bi2014b"),
    DBMeta("bi2015a-Flash Duration 110ms", :P300, _P300, 54, "bi2015a-1"),
    DBMeta("bi2015a-Flash Duration 80ms", :P300, _P300, 54, "bi2015a-2"),
    DBMeta("bi2015a-Flash Duration 50ms", :P300, _P300, 54, "bi2015a-3"),
    DBMeta("BNCI2014009-None", :P300, _P300, 96, "BNCI2014009"),
    DBMeta("BNCI2015003-Train", :P300, _P300, 150, "BNCI2015003-Train"),
    DBMeta("BNCI2015003-Test", :P300, _P300, 150, "BNCI2015003-Test"),
    DBMeta("Cattan2019-Personal Computer (PC)", :P300, _P300, 120, "Cattan-PC"),
    DBMeta("Cattan2019-Virtual Reality (VR)", :P300, _P300, 120, "Cattan-VR"),
    DBMeta("EPFLP300-Run 1 - Television", :P300, _P300, 18, "EPFLP300-1"),
    DBMeta("EPFLP300-Run 2 - Telephone", :P300, _P300, 18, "EPFLP300-2"),
    DBMeta("EPFLP300-Run 3 - Lamp", :P300, _P300, 18, "EPFLP300-3"),
    DBMeta("EPFLP300-Run 4 - Door", :P300, _P300, 18, "EPFLP300-4"),
    DBMeta("EPFLP300-Run 5 - Window", :P300, _P300, 18, "EPFLP300-5"),
    DBMeta("EPFLP300-Run 6 - Radio", :P300, _P300, 18, "EPFLP300-6"),
    DBMeta("Lee2019_ERP-Train", :P300, _P300, 330, "Lee2019_ERP-Train"),
    DBMeta("Lee2019_ERP-Test", :P300, _P300, 360, "Lee2019_ERP-Test"),
]

# Folders in `dir` downloaded from a version of the corpus published before December 2026,
# i.e., named as a database in that version and not in the current one (e.g., `Cho2017`, `Cattan-PC`).
# Five databases kept their name (e.g., `BNCI2014002-Train`): they cannot be told apart and are not returned.
function _oldFolders(dir::AbstractString)
    isdir(dir) || return String[]
    current = Set(db.name for db ∈ DB_CATALOG)
    old = Set(db.oldName for db ∈ DB_CATALOG if db.oldName ∉ current)
    return [joinpath(dir, f) for f ∈ readdir(dir) if f ∈ old && isdir(joinpath(dir, f))]
end

# Filters the database catalog according to paradigm, classes and/or minimum number of trials.
function filterDB(
    paradigm::Union{Symbol, Nothing}=nothing;
    classes::Union{Vector{String}, Nothing}=nothing,
    minTrials::Union{Int64, Nothing}=nothing
)
    return filter(DB_CATALOG) do db
        (paradigm === nothing || db.paradigm == paradigm) &&
        (classes === nothing || all(c -> c in db.classes, classes)) &&
        (minTrials === nothing || db.minTrials ≥ minTrials)
    end
end


#=
function safe_download(url, localpath)
    open(localpath, "w") do io
        download(url, io)
    end
end
=#

# Status of a download job
const _QUEUED, _DOWNLOADING, _EXTRACTING, _DONE, _FAILED, _SKIPPED = 0, 1, 2, 3, 4, 5

# A database to download and extract. The atomic fields are written by the task running the job
# and read concurrently by the REPL progress printer and by the GUI.
struct _Job
    name     :: String               # database name, i.e., folder created by the extraction
    url      :: String
    basepath :: String               # folder where the database folder is created
    status   :: Threads.Atomic{Int}
    nowB     :: Threads.Atomic{Int}  # downloaded bytes
    totalB   :: Threads.Atomic{Int}  # size of the zip archive in bytes (0 if unknown)
end

_Job(name, url, basepath, totalB = 0) =
    _Job(name, url, basepath, Threads.Atomic{Int}(_QUEUED), Threads.Atomic{Int}(0), Threads.Atomic{Int}(totalB))

_finished(job::_Job) = job.status[] ∈ (_DONE, _FAILED, _SKIPPED)

# The licenses archive is downloaded with the databases but is not a database: it is not counted as one.
_isDB(job::_Job) = job.name != LICENSES

_fmtSize(b) = b ≥ 1e9 ? "$(round(b / 1e9; digits = 2)) GB" : "$(round(b / 1e6; digits = 1)) MB"

# Fraction of bytes downloaded and summary text of the jobs not skipped.
# The bytes of the failed jobs are not counted, otherwise the total would never be reached.
function _progress(jobs)
    active = filter(j -> j.status[] != _SKIPPED, jobs)
    isempty(active) && return 0.0, ""
    counted = filter(j -> j.status[] != _FAILED, active)
    nowB, totalB = sum(j -> j.nowB[], counted; init = 0), sum(j -> j.totalB[], counted; init = 0)
    frac = totalB > 0 ? min(nowB / totalB, 1.0) : 0.0
    # the bytes of the licenses archive are counted, but not the archive as a database
    dbs = filter(_isDB, active)
    nDone = count(j -> j.status[] == _DONE, dbs)
    nFailed = count(j -> j.status[] == _FAILED, dbs)
    txt = "$(round(Int, 100 * frac))% ($(_fmtSize(nowB)) of $(_fmtSize(totalB))) · $(nDone) of $(length(dbs)) databases done"
    nFailed > 0 && (txt *= ", $(nFailed) failed")
    return frac, txt
end

# Extract the zip archive of a database in `basepath`. The archives of the corpus contain a top folder
# named as the database; an archive without it is extracted in `basepath/name`, so that the result is the same.
# The file is opened here rather than by `ZipFile.Reader(zippath)`, which leaves it open if the archive is invalid
# (on Windows an open file cannot be removed).
function _extract(zippath, basepath, name)
    open(zippath) do io
        reader = ZipFile.Reader(io)
        root = all(f -> startswith(f.name, name * "/"), reader.files) ? basepath : joinpath(basepath, name)
        for f ∈ reader.files
            dest = joinpath(root, f.name)
            if endswith(f.name, "/")
                mkpath(dest)
            else
                mkpath(dirname(dest))
                write(dest, read(f))
            end
        end
    end
end

function _runJob!(job::_Job, sem::Base.Semaphore, deleteZip::Bool)
    zippath = joinpath(job.basepath, job.name * ".zip")
    try
        # the semaphore bounds the concurrent downloads only: it is released before the extraction,
        # so that the next download starts while this archive is extracted
        Base.acquire(sem) do
            job.status[] = _DOWNLOADING
            mkpath(job.basepath)
            Downloads.download(job.url, zippath; timeout = 10800, # 3h timeout
                progress = (total, now) -> (total > 0 && (job.totalB[] = total); job.nowB[] = now))
        end
        job.status[] = _EXTRACTING
        _extract(zippath, job.basepath, job.name)
        deleteZip && rm(zippath; force = true)
        job.status[] = _DONE
    catch e
        job.status[] = _FAILED
        # an incomplete zip or database folder would make the next run skip this database
        rm(zippath; force = true)
        rm(joinpath(job.basepath, job.name); force = true, recursive = true)
        println()
        @error "FIIBCIcorpus.DownloadFII, function downloadDB: error downloading $(job.name)" exception = e
    end
    return nothing
end

# Download and extract the databases of `jobs`, skipping those whose folder exists already.
# Up to `nDownloads` archives are downloaded at the same time (this is I/O bound and does not need threads),
# while the extractions (CPU bound) run in parallel on the threads available (see `Threads.nthreads()`).
# A progress bar is printed in the REPL if `verbose` is true.
function _runJobs!(jobs::Vector{_Job}; deleteZip::Bool = true, nDownloads::Int = 4, verbose::Bool = true)
    for job ∈ jobs
        if isdir(joinpath(job.basepath, job.name))
            job.status[] = _SKIPPED
        else
            # a zip left by an interrupted download
            rm(joinpath(job.basepath, job.name * ".zip"); force = true)
        end
    end

    skipped = [j.name for j ∈ jobs if j.status[] == _SKIPPED && _isDB(j)]
    todo = filter(j -> j.status[] == _QUEUED, jobs)

    if verbose && !isempty(skipped)
        println()
        println(titleFont, "The download of the following databases has been skipped as a folder with the same name exists already in the destination directory: ", defaultFont)
        println(greyFont, join(skipped, ", "), defaultFont)
    end

    if isempty(todo)
        verbose && println(titleFont, "No database has been downloaded.", defaultFont)
        return jobs
    end

    if verbose
        println(titleFont, "\nFIIBCIcorpus is downloading the FII BCI corpus", defaultFont)
        println(greyFont, "$(count(_isDB, todo)) databases$(all(_isDB, todo) ? "" : " and their licenses"), up to $(nDownloads) downloads at a time, extraction on $(Threads.nthreads()) threads.", defaultFont)
        println(greyFont, "You can keep using julia in the meanwhile,", defaultFont)
        println(greyFont, "while killing the REPL will interrupt the process.", defaultFont)
    end

    sem = Base.Semaphore(max(nDownloads, 1))
    printer = verbose ? (@async while true
        allDone = all(_finished, todo) # evaluated before printing, so that the last line is complete
        print("\rDownload progress: ", _progress(todo)[2], "        ")
        flush(stdout)
        allDone && break
        sleep(0.5)
    end) : nothing

    @sync for job ∈ todo
        Threads.@spawn _runJob!(job, sem, deleteZip)
    end

    if verbose
        wait(printer)
        failed = [j.name for j ∈ todo if j.status[] == _FAILED && _isDB(j)]
        println()
        isempty(failed) || println(titleFont, "The download of the following databases has failed: ", defaultFont, join(failed, ", "))
        any(j -> j.status[] == _FAILED && !_isDB(j), todo) && println(titleFont, "The download of the licenses has failed.", defaultFont)
        println(titleFont, "Download process terminated.", defaultFont)
    end
    return jobs
end


"""
```julia
function corpusDir()
```

Return the default directory of the
[FII BCI corpus](@ref "FII BCI Corpus Overview"),
that is, folder *FII_BCI_Corpus* in the *homedir* (e.g., `C:\\Users\\Name\\FII_BCI_Corpus` on Windows),
where [`downloadDB`](@ref) downloads it by default.

If this folder does not exist, a warning is printed and `nothing` is returned. In an interactive session,
the user is first asked in the REPL whether to launch the GUI of [`downloadDB`](@ref) to download the corpus.
Since the download runs in the background, call `corpusDir()` again once it has ended.

If the corpus has been downloaded in another folder, that folder must be given explicitly
to the functions using it (e.g., argument `corpusdir` of
[`selectDB`](@ref FIIBCIcorpus.Database.selectDB)).

**Return** the path of the corpus as a `String`, or `nothing` if it is not found.

**See Also** [`downloadDB`](@ref)

**Example**
```julia
using FIIBCIcorpus

# get the full path of all .npz (data) files of database AlexMI-None
db = loadDB(joinpath(corpusDir(), "MI", "AlexMI-None"))

# process the data file by file ...

```
"""
function corpusDir()
    path = joinpath(homedir(), CORPUS_DIR)
    isdir(path) && return path

    @warn "FIIBCIcorpus.DownloadFII, function corpusDir: the FII BCI Corpus has not been found in its default location $(path)."
    # no prompt in non-interactive sessions (scripts, tests, CI), which would block on stdin
    isinteractive() || return nothing

    print("The GUI to download the FII BCI Corpus is about to be launched. Proceed? [y/n] ")
    if lowercase(strip(readline())) ∈ ("y", "yes")
        # the GUI is not displayed automatically when called from inside a function
        display(downloadDB())
        @info "Once the download has ended, call the function again."
    end
    return nothing
end
