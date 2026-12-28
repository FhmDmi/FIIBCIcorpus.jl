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

# Name of the corpus folder created by the GUI, in the homedir unless another folder is chosen or registered.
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

# File written next to the downloaded databases (e.g., in `FII_BCI_Corpus/MI`), recording the Zenodo version of each
# database: id and publication date of the record version, md5 checksum of the zip archive. The records have no
# version number, while an archive keeps its checksum in a new version if the database has not changed,
# so that the checksum tells which databases have been updated.
const VERSION_FILE = "corpus_version.json"

const _Version = @NamedTuple{record::Int, published::String, md5::String}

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

# Versions recorded in folder `dir` (database name => version); empty if there is no version file or it cannot be read.
# The file is read with `read` and not `JSON.parsefile`, which in JSON 0.21 memory-maps it: on Windows a mapped file
# cannot be written until the mapping is garbage-collected, so the next download could not record its version.
function _readVersions(dir::AbstractString)
    file = joinpath(dir, VERSION_FILE)
    isfile(file) || return Dict{String, _Version}()
    try
        return Dict{String, _Version}(String(k) => (record = Int(v["record"]), published = String(v["published"]), md5 = String(v["md5"]))
                                      for (k, v) ∈ JSON.parse(read(file, String)))
    catch e
        @warn "FIIBCIcorpus.DownloadFII: the version file $(file) cannot be read and is ignored" exception = e
        return Dict{String, _Version}()
    end
end

_writeVersions(dir::AbstractString, versions) =
    write(joinpath(dir, VERSION_FILE), JSON.json(Dict(k => Dict("record" => v.record, "published" => v.published, "md5" => v.md5)
                                                      for (k, v) ∈ versions)))

# State of database (or licenses) `name` in folder `dir`, given the versions recorded there (`here`) and the latest
# versions on Zenodo (`latest`, empty if unknown): `:absent`, `:unknown` (downloaded before the versions were recorded),
# `:present` (the latest version is not known), `:uptodate` or `:outdated`.
function _dbState(dir, name, here, latest)
    isdir(joinpath(dir, name)) || return :absent
    haskey(here, name) || return :unknown
    haskey(latest, name) || return :present
    return here[name].md5 == latest[name].md5 ? :uptodate : :outdated
end

_dbNames(names, state, dir, here, latest) = [n for n ∈ names if _dbState(dir, n, here, latest) == state]

# Text warning about the databases `names` in folder `dir` with a newer version on Zenodo or with an unknown version,
# or `nothing`. `update` tells how to update the outdated databases, `redownload` how to record the unknown versions.
function _versionMessage(dir, names, here, latest; update,
                         redownload = "To know whether they are up to date, download them again with `downloadDB()`, checking \"Overwrite existing data\".")
    outdated, unknown = _dbNames(names, :outdated, dir, here, latest), _dbNames(names, :unknown, dir, here, latest)
    msg = String[]
    isempty(outdated) || push!(msg, "a new version of the following databases of the FII BCI corpus is available: $(join(outdated, ", ")). $update")
    isempty(unknown) || push!(msg, "the version of the following databases of the FII BCI corpus is unknown, since they have been downloaded before their version was recorded: $(join(unknown, ", ")). $redownload")
    return isempty(msg) ? nothing : join(msg, "\n")
end

# Folders already checked by `_checkVersions` in this Julia session
const _CHECKED = Set{String}()

# Warning about the databases of the FII BCI corpus among `names` in folder `dir` (paradigm `paradigm`) with a newer
# version on Zenodo or an unknown version, or `nothing`. Each folder is checked once per Julia session.
# Zenodo is queried only if versions have been recorded, with a short timeout; nothing is reported if it cannot be reached.
function _checkVersions(dir, paradigm, names; timeout::Real = 5)
    dir = normpath(abspath(dir))
    dir ∈ _CHECKED && return nothing
    push!(_CHECKED, dir)
    catalog = Set(db.name for db ∈ DB_CATALOG)
    names = [n for n ∈ names if n ∈ catalog]
    here = _readVersions(dir)
    latest = any(n -> haskey(here, n), names) ? _latestVersions(paradigm; timeout) : Dict{String, _Version}()
    return _versionMessage(dir, names, here, latest;
                           update = "Update them with `downloadDB()`: the selected databases with a new version are replaced when downloading.")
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
    version  :: Union{_Version, Nothing}  # Zenodo version of the archive, recorded once downloaded (nothing if unknown)
end

_Job(name, url, basepath, totalB = 0, version = nothing) =
    _Job(name, url, basepath, Threads.Atomic{Int}(_QUEUED), Threads.Atomic{Int}(0), Threads.Atomic{Int}(totalB), version)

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

# Error of a download that is not worth retrying (e.g., the archive does not exist)
struct _NoRetry <: Exception
    msg::String
end
Base.showerror(io::IO, e::_NoRetry) = print(io, e.msg)

# Download the archive of `job` to `zippath`. A transfer cut by the server, which happens with large archives
# when several are downloaded at the same time, is resumed where it stopped with an HTTP range request,
# up to `retries` times, waiting 1, 2, 4, ... seconds. A server ignoring the range (status 200) restarts the archive.
# The size of the archive is checked against the size given by Zenodo (`job.totalB` before the download), if known.
function _download!(job::_Job, zippath; retries::Int = 5)
    expected = job.totalB[]
    http = startswith(job.url, "http")
    rm(zippath; force = true)
    for attempt ∈ 0:retries
        offset = isfile(zippath) ? filesize(zippath) : 0
        expected > 0 && offset > expected && (rm(zippath); offset = 0)
        expected > 0 && offset == expected && return nothing   # complete, although the last transfer failed
        try
            resp = open(zippath, offset > 0 ? "a" : "w") do io
                Downloads.request(job.url; output = io, timeout = 10800, # 3h per attempt
                    headers = offset > 0 ? ["Range" => "bytes=$offset-"] : Pair{String, String}[],
                    progress = (total, now, _, _) -> (total > 0 && (job.totalB[] = offset + total); job.nowB[] = offset + now))
            end
            # the body of an error response must not stay in the archive
            if http && !(200 ≤ resp.status < 300)
                open(io -> truncate(io, offset), zippath, "r+")
                msg = "HTTP status $(resp.status) for $(job.url)"
                resp.status ∈ (408, 429) || resp.status ≥ 500 ? error(msg) : throw(_NoRetry(msg))
            end
            if offset > 0 && resp.status == 200
                rm(zippath; force = true)
                error("the server ignored the request to resume the download: restarting it")
            end
            size = filesize(zippath)
            expected > 0 && size != expected && error("incomplete archive ($size of $expected bytes)")
            return nothing
        catch e
            # a local file (file://, used in the tests) is not resumed
            (!http || e isa _NoRetry || attempt == retries) && rethrow()
            println()
            @warn "FIIBCIcorpus.DownloadFII, function downloadDB: download of $(job.name) interrupted, resuming it ($(attempt + 1)/$retries)" exception = e
            sleep(2^attempt)
        end
    end
end

function _runJob!(job::_Job, sem::Base.Semaphore, deleteZip::Bool, retries::Int)
    zippath = joinpath(job.basepath, job.name * ".zip")
    try
        # the semaphore bounds the concurrent downloads only: it is released before the extraction,
        # so that the next download starts while this archive is extracted
        Base.acquire(sem) do
            job.status[] = _DOWNLOADING
            mkpath(job.basepath)
            _download!(job, zippath; retries)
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
# A progress bar is printed in the REPL if `verbose` is true. An interrupted download is resumed up to `retries` times.
function _runJobs!(jobs::Vector{_Job}; deleteZip::Bool = true, nDownloads::Int = 4, verbose::Bool = true, retries::Int = 5)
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
        Threads.@spawn _runJob!(job, sem, deleteZip, retries)
    end

    # record the version of the downloaded archives (written here, by a single task).
    # The databases are downloaded anyway: a failure is reported, but does not stop the download process.
    for dir ∈ unique(j.basepath for j ∈ todo)
        done = [j for j ∈ todo if j.basepath == dir && j.status[] == _DONE && !isnothing(j.version)]
        isempty(done) && continue
        try
            versions = _readVersions(dir)
            foreach(j -> versions[j.name] = j.version, done)
            _writeVersions(dir, versions)
        catch e
            println()
            @warn "FIIBCIcorpus.DownloadFII, function downloadDB: the version of the downloaded databases could not be recorded in $(joinpath(dir, VERSION_FILE))" exception = e
        end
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


# File of the homedir holding the path of the corpus. It depends neither on the Julia nor on the package version,
# and `homedir()` exists on all platforms. The path is evaluated at call time, not at precompilation time.
_configFile() = joinpath(homedir(), ".FIIBCIcorpus.json")

# Corpus folder registered by `registerCorpus`, existing or not, or `nothing`.
# As in `_readVersions`, the file is not read with `JSON.parsefile`, which locks it on Windows with JSON 0.21.
function _registeredDir()
    file = _configFile()
    isfile(file) || return nothing
    try
        return String(JSON.parse(read(file, String))["corpus"])
    catch e
        @warn "FIIBCIcorpus.DownloadFII: file $(file), holding the path of the FII BCI Corpus, cannot be read and is ignored" exception = e
        return nothing
    end
end

# Registered corpus folder or, if none is registered, folder *FII_BCI_Corpus* of the homedir; `nothing` if it does not exist.
# A registered folder that has disappeared (e.g., on an external drive) is not silently replaced by the one of the homedir.
function _findCorpus()
    dir = something(_registeredDir(), joinpath(homedir(), CORPUS_DIR))
    return isdir(dir) ? dir : nothing
end

function _notFoundMessage()
    dir = _registeredDir()
    return (isnothing(dir) ? "no folder of the FII BCI Corpus is registered on this computer." :
                             "the registered folder of the FII BCI Corpus does not exist (any more): $(dir)") * """

    - If you have already downloaded the corpus, run `registerCorpus(path)`, where `path` is the folder holding subfolders MI and/or P300.
    - Otherwise, run `downloadDB()` to download it with the GUI: its folder is registered at the end of the download."""
end

_isParadigm(name) = name ∈ ("MI", "P300")
_hasParadigm(dir) = any(p -> isdir(joinpath(dir, p)), ("MI", "P300"))
_hasDB(dir) = any(db -> isdir(joinpath(dir, db.name)) || isdir(joinpath(dir, db.oldName)), DB_CATALOG)

# Corpus folder (i.e., holding `MI` and/or `P300`) meant by a user giving folder `path`, which may be
# the corpus folder, the folder of a paradigm, or the folder where the corpus folder is or is to be created.
function _corpusFolder(path::AbstractString)
    path = normpath(abspath(expanduser(path)))
    isempty(basename(path)) && (path = dirname(path)) # trailing separator
    _hasParadigm(path) && return path
    _isParadigm(basename(path)) && _hasDB(path) && return dirname(path)
    sub = joinpath(path, CORPUS_DIR)
    return isdir(sub) || basename(path) != CORPUS_DIR ? sub : path
end


"""
```julia
function registerCorpus(path::String)
```

Register `path` as the folder of the
[FII BCI corpus](@ref "FII BCI Corpus Overview") on this computer.

Use this function if you have already downloaded the corpus, for example manually, or if you have moved its folder.
There is no need to call it after a download with the GUI of [`downloadDB`](@ref), which does it.

The path is written in file *.FIIBCIcorpus.json* of the *homedir* (e.g., `C:\\Users\\Name\\.FIIBCIcorpus.json` on Windows),
thus it is found by [`dirCorpus`](@ref) and [`selectDB`](@ref FIIBCIcorpus.Database.selectDB) in all Julia sessions, also after
updating Julia or the package. Only one folder is registered: a new one replaces the previous one.

**Arguments**
- `path`: the folder holding the subfolders of the paradigms, *MI* and/or *P300*, wherein each database has its own folder:

```
path
├── MI
│   ├── AlexMI-None
│   └── ...
└── P300
    ├── bi2012-Training
    └── ...
```
The folder holding folder *FII_BCI_Corpus* and the folder of a paradigm are accepted as well.

**Return** the path of the registered folder as a `String`. An error is thrown if no folder *MI* or *P300* is found.

**See Also** [`dirCorpus`](@ref), [`downloadDB`](@ref)

**Example**
```julia
using FIIBCIcorpus

registerCorpus(joinpath(homedir(), "Documents", "My Data", "FII_BCI_Corpus"))

# on Windows, use `raw` to paste a path as it is, without doubling the backslashes
registerCorpus(raw"C:\\Users\\Name\\Documents\\My Data\\FII_BCI_Corpus")

DB_MI = selectDB(:MI; classes = ["left_hand", "right_hand"]);
```
"""
function registerCorpus(path::String)
    dir, old = _corpusFolder(path), _registeredDir()
    _hasParadigm(dir) || throw(ArgumentError("FIIBCIcorpus.DownloadFII, function registerCorpus: the FII BCI Corpus has not been found in $(path). " *
        "Pass the folder holding subfolders MI and/or P300, wherein each database has its own folder (e.g., MI/AlexMI-None)"))
    write(_configFile(), JSON.json(Dict("corpus" => dir)))
    @info "The folder of the FII BCI Corpus is registered: $(dir)" * (old ∈ (nothing, dir) ? "" : "\nIt replaces $(old)")
    return dir
end


"""
```julia
function dirCorpus()
```

Return the folder of the
[FII BCI corpus](@ref "FII BCI Corpus Overview") on this computer, that is, the folder registered by
[`downloadDB`](@ref) at the end of a download or by [`registerCorpus`](@ref).

If no folder has ever been registered, folder *FII_BCI_Corpus* in the *homedir*
(e.g., `C:\\Users\\Name\\FII_BCI_Corpus` on Windows) is returned if it exists.

If the corpus is not found, a warning explains how to register or download it and `nothing` is returned.
In interactive sessions, this warning is also printed when the package is loaded.

**Return** the path of the corpus as a `String`, or `nothing` if it is not found.

**See Also** [`registerCorpus`](@ref), [`downloadDB`](@ref)

**Example**
```julia
using FIIBCIcorpus

# get the full path of all .npz (data) files of database AlexMI-None
db = loadDB(joinpath(dirCorpus(), "MI", "AlexMI-None"))

# process the data file by file ...

```
"""
function dirCorpus()
    dir = _findCorpus()
    isnothing(dir) && @warn "FIIBCIcorpus.DownloadFII, function dirCorpus: $(_notFoundMessage())"
    return dir
end
