using Bonito
using ZipFile
using NativeFileDialog
using IsURL
using JSON
using HTTP
using Downloads
import Bonito.TailwindDashboard as D

include("db_catalog.jl")
include("styles.jl")


const _RecordFile = @NamedTuple{url::String, size::Int, version::_Version}

# Version of an archive of a Zenodo record version `r` (parsed JSON), as recorded in `VERSION_FILE`
_version(r, file) = (record = Int(r["id"]), published = String(r["metadata"]["publication_date"]),
                     md5 = replace(String(file["checksum"]), "md5:" => ""))

# Download URL, size in bytes and version of the zip archives of the latest version of the records of `paradigms`,
# read from the Zenodo API, as a dictionary (paradigm, archive name without ".zip") => (url, size, version).
# The URLs given by Zenodo are percent-encoded (the names hold spaces and parentheses).
# A record that cannot be read (e.g., offline, or no answer within `timeout` seconds) is missing from the dictionary.
# `Downloads` is used rather than HTTP, whose timeout keywords differ between HTTP 1 and 2.
function _recordFiles(paradigms = (:MI, :P300); timeout::Real = Inf, verbose::Bool = true)
    files = Dict{Tuple{Symbol, String}, _RecordFile}()
    for (paradigm, record) ∈ ((:MI, MI_RECORD), (:P300, P300_RECORD))
        paradigm ∈ paradigms || continue
        try
            r = JSON.parse(String(take!(Downloads.download(record, IOBuffer(); timeout))))
            for f ∈ r["files"]
                endswith(f["key"], ".zip") || continue
                files[(paradigm, replace(f["key"], r"\.zip$" => ""))] = (url = f["links"]["self"], size = f["size"], version = _version(r, f))
            end
        catch e
            verbose && @warn "FIIBCIcorpus.DownloadFII, function downloadDB: the $(paradigm) record could not be read from Zenodo" exception = e
        end
    end
    return files
end

# Latest versions of the archives of the record of `paradigm` (name => version), from the files of `_recordFiles`
_latestVersions(files, paradigm) = Dict{String, _Version}(n => f.version for ((p, n), f) ∈ files if p == paradigm)
_latestVersions(paradigm::Symbol; timeout::Real = 5) = _latestVersions(_recordFiles((paradigm,); timeout, verbose = false), paradigm)

# Status of a database in the destination folder, shown in the GUI table
_stateText(state::Symbol) = state == :absent ? "" : state == :outdated ? "⚠️ new version" :
                            state == :unknown ? "✓ (version unknown)" : "✓ (present)"

# Remove the folders of the databases (or licenses) among `names` in folder `dir` with a newer version on Zenodo,
# so that they are downloaded again. Return the names of the removed folders.
function _removeOutdated!(dir, names, latest)
    outdated = _dbNames(names, :outdated, dir, _readVersions(dir), latest)
    for n ∈ outdated
        println("A new version of $(n) is available: removing $(joinpath(dir, n))")
        rm(joinpath(dir, n); force = true, recursive = true)
    end
    return outdated
end

# Warn that `folders` come from a version of the corpus published before December 2026.
_warnOldFolders(folders) = isempty(folders) ||
    @warn "FIIBCIcorpus.DownloadFII, function downloadDB: the following folders come from a previous version of the FII BCI corpus, whose databases have been renamed. They are ignored by `selectDB`. It is strongly recommended to download the databases again with \"Overwrite existing data\" checked, which deletes these folders:\n$(join(folders, "\n"))"

# Status text of a job shown in the GUI table
function _statusText(job::_Job)
    s = job.status[]
    s == _QUEUED      && return "queued"
    s == _DOWNLOADING && return "⬇ $(job.totalB[] > 0 ? round(Int, 100 * job.nowB[] / job.totalB[]) : 0)%"
    s == _EXTRACTING  && return "extracting"
    s == _DONE        && return "✓"
    s == _FAILED      && return "✗ failed"
    return "✓ (present)"
end

# Copy the state of the jobs into the Observables of the GUI.
# Called only from the GUI task, as the Observables are not updated by the download tasks.
function _updateGUI!(jobs, status, progress, totalProgress, totalText)
    for job ∈ jobs
        # the licenses job has no row in the table: it counts in the total progress only
        haskey(status, job.name) || continue
        progress[job.name][] = job.totalB[] > 0 ? min(job.nowB[] / job.totalB[], 1.0) : 0.0
        status[job.name][] = _statusText(job)
    end
    totalProgress[], totalText[] = _progress(jobs)
end


# Launches the interactive GUI to browse, filter and download databases from the FII BCI corpus.
function _downloadDB(; nDownloads::Int = 4)

    app = App() do session

        # URL and size of the archives, read from Zenodo without delaying the rendering
        files = Observable(Dict{Tuple{Symbol, String}, _RecordFile}())
        @async files[] = _recordFiles()
        _size(fs, db) = haskey(fs, (db.paradigm, db.name)) ? fs[(db.paradigm, db.name)].size : nothing

        # state of each database, kept when the filters change
        selected = Dict(db.name => Observable(true) for db ∈ DB_CATALOG)
        status   = Dict(db.name => Observable("") for db ∈ DB_CATALOG)
        progress = Dict(db.name => Observable(0.0) for db ∈ DB_CATALOG)
        running  = Observable(false)
        message  = Observable("")
        oldMessage = Observable("")
        versionMessage = Observable("")
        # warning about the databases `dbs` in folder `dest` with a new or unknown version
        function setVersionMessage(dbs, dest, fs)
            latest = isempty(dbs) ? Dict{String, _Version}() : _latestVersions(fs, first(dbs).paradigm)
            msg = _versionMessage(dest, [db.name for db ∈ dbs], _readVersions(dest), latest;
                                  update = "They are replaced if selected when pressing \"Download Now\".",
                                  redownload = "Check \"Overwrite existing data\" to download them again and record their version.")
            versionMessage[] = isnothing(msg) ? "" : join(("⚠️ " * uppercasefirst(l) for l ∈ split(msg, '\n')), "\n")
        end
        totalProgress = Observable(0.0)
        totalText     = Observable("")

        ### Paradigm
        dropdown = D.Dropdown("Paradigm", [:MI, :P300])

        ### minTrials (an invalid entry is replaced by 0)
        numberinput = D.TextField("0")
        minTrials = map(t -> something(tryparse(Int, strip(t)), -1), numberinput.value)

        mintrials = DOM.div(
            numberinput,
            DOM.span("Minimum Trials per class (enter an Integer)"; style = number_inuput_style),
            DOM.div(map(n -> n < 0 ? "⚠️ not a non-negative integer: 0 is used" : "", minTrials); style = warning_style),
        )

        ### MI classes. They are hidden for P300, since all P300 databases have the same classes
        checks = [(cb = D.Checkbox("", false), label = c) for c ∈ MI_CLASSES]

        checkbox_widgets = DOM.div(
            (D.FlexRow(c.cb, DOM.span(c.label; style = class_label_style); style = class_row_style) for c ∈ checks)...;
            hidden = map(p -> p != :MI, dropdown.value),
        )

        selected_classes = map((c.cb.value for c ∈ checks)...) do vs...
            [checks[i].label for i ∈ eachindex(vs) if vs[i]]
        end

        # Filter DBs based on UI inputs
        filtered = map(dropdown.value, minTrials, selected_classes) do p, t, cls
            filterDB(p; classes = (p == :MI && !isempty(cls)) ? cls : nothing, minTrials = max(t, 0))
        end

        ### Destination: <root>/FII_BCI_Corpus/<paradigm>
        # default root folder, evaluated when the GUI is rendered (not at precompilation time)
        root = Observable(homedir())
        destination = map((r, p) -> joinpath(r, CORPUS_DIR, string(p)), root, dropdown.value)

        # Lets the user choose the destination folder via native OS file dialog.
        path_button = Button("Choose path "; style = path_button_style)

        on(path_button.value) do click::Bool
            click || return
            folder = pick_folder()
            # `pick_folder` returns "" if the dialog is cancelled
            if folder === nothing || isempty(folder)
                @info "No folder chosen. The corpus will be downloaded in $(joinpath(root[], CORPUS_DIR))"
                return
            end
            root[] = folder
            println()
            @info "The corpus will be downloaded in $(joinpath(folder, CORPUS_DIR))"
            # only the default location is found automatically by `corpusDir`
            if normpath(folder) != normpath(homedir())
                @info "This is not the default location. Pass `corpusdir = \"$(joinpath(folder, CORPUS_DIR))\"` to `selectDB` to use this corpus."
            end
        end

        # Handles deletion of existing downloaded folders when enabled.
        overwrite_checkbox = D.Checkbox("Overwrite existing data ", false)

        # Button to start the download, disabled while a download is running
        download_button = Button("Download Now "; style = download_button_style, disabled = running)

        on(download_button.value) do click::Bool
            (click && !running[]) || return
            dbs = [db for db ∈ filtered[] if selected[db.name][]]
            if isempty(dbs)
                message[] = "⚠️ No database selected."
                return
            end

            # the archives may not have been read yet, or Zenodo was not reachable when the GUI was rendered
            isempty(files[]) && (files[] = _recordFiles())
            fs = files[]
            paradigms = unique(db.paradigm for db ∈ dbs)
            if any(p -> !any(k -> k[1] == p, keys(fs)), paradigms)
                message[] = "✗ The Zenodo record could not be read (see the REPL). Check the connection and try again."
                return
            end

            basepath(p::Symbol) = joinpath(root[], CORPUS_DIR, string(p))
            basepath(db::DBMeta) = basepath(db.paradigm)

            if overwrite_checkbox.value[]
                @info "Overwrite enabled — removing the existing folders of the selected databases first..."
                # the folder of a database in a previous version of the corpus is removed as well,
                # and so is the licenses folder, which is downloaded again with the databases
                folders = [[joinpath(basepath(db), n) for db ∈ dbs for n ∈ unique((db.name, db.oldName))];
                           [joinpath(basepath(p), LICENSES) for p ∈ paradigms]]
                for folder ∈ folders
                    if isdir(folder)
                        println("Removing existing folder: $(folder)")
                        rm(folder; force = true, recursive = true)
                    end
                end
            else
                @info "Overwrite disabled — keeping existing data, except the databases with a new version."
            end
            # the selected databases and the licenses with a new version on Zenodo are replaced, also without Overwrite
            for p ∈ paradigms
                _removeOutdated!(basepath(p), [[db.name for db ∈ dbs if db.paradigm == p]; LICENSES], _latestVersions(fs, p))
            end
            _warnOldFolders(reduce(vcat, (_oldFolders(basepath(p)) for p ∈ paradigms)))

            println()
            println(titleFont, "Selected databases:", defaultFont)
            for (d, db) ∈ enumerate(dbs)
                print(greyFont, d, defaultFont, " - ", db.name, "; ")
            end
            println()

            missingDBs = [db.name for db ∈ dbs if !haskey(fs, (db.paradigm, db.name))]
            isempty(missingDBs) || @warn "FIIBCIcorpus.DownloadFII, function downloadDB: the following databases are not in the Zenodo record and are not downloaded: $(join(missingDBs, ", "))"
            # the licenses of the databases of a paradigm are always downloaded with them
            job(p, name) = (f = fs[(p, name)]; _Job(name, f.url, basepath(p), f.size, f.version))
            jobs = [[job(db.paradigm, db.name) for db ∈ dbs if haskey(fs, (db.paradigm, db.name))];
                    [job(p, LICENSES) for p ∈ paradigms if haskey(fs, (p, LICENSES))]]
            running[] = true
            message[] = "Downloading in $(joinpath(root[], CORPUS_DIR))…"

            # the download runs in the background, so that the GUI stays responsive
            task = Threads.@spawn _runJobs!(jobs; nDownloads)

            # the Observables are updated only from this task, running on the thread of the GUI
            @async begin
                while !istaskdone(task)
                    _updateGUI!(jobs, status, progress, totalProgress, totalText)
                    sleep(0.5)
                end
                _updateGUI!(jobs, status, progress, totalProgress, totalText)
                # the error of a failed task is not printed otherwise
                istaskfailed(task) && @error "FIIBCIcorpus.DownloadFII, function downloadDB: the download has been interrupted" exception = (task.exception, task.backtrace)
                nFailed = count(j -> j.status[] == _FAILED && _isDB(j), jobs)
                licFailed = any(j -> j.status[] == _FAILED && !_isDB(j), jobs)
                message[] = istaskfailed(task) ? "✗ The download has been interrupted (see the REPL)." :
                            nFailed > 0 || licFailed ? "⚠️ Download terminated, failed for $(nFailed) database(s)$(licFailed ? " and for the licenses" : "") (see the REPL)." :
                            "✓ Download terminated."
                setVersionMessage(filtered[], destination[], files[])
                running[] = false
            end
        end

        # Summary of the selected databases
        selectionSummary = map(filtered, files, values(selected)...) do dbs, fs, _...
            sel = [db for db ∈ dbs if selected[db.name][]]
            nUnknown = count(db -> isnothing(_size(fs, db)), sel)
            txt = "$(length(sel)) of $(length(dbs)) databases selected, $(_fmtSize(sum(db -> something(_size(fs, db), 0), sel; init = 0)))"
            nUnknown > 0 ? txt * " (size unknown for $(nUnknown))" : txt
        end

        # Formats the filtered database list into a styled Bonito dashboard table.
        displayList = map(filtered, files, destination) do dbs, fs, dest
            # the status of the databases not being downloaded reflects the destination folder
            # and the version recorded there, compared with the latest version on Zenodo (if already read)
            here = _readVersions(dest)
            latest = isempty(dbs) ? Dict{String, _Version}() : _latestVersions(fs, first(dbs).paradigm)
            if !running[]
                for db ∈ dbs
                    status[db.name][] = _stateText(_dbState(dest, db.name, here, latest))
                    progress[db.name][] = 0.0
                end
            end
            setVersionMessage(dbs, dest, fs)
            old = _oldFolders(dest)
            oldMessage[] = isempty(old) ? "" :
                "⚠️ Folders of a previous version of the corpus found in the destination folder ($(join(basename.(old), ", "))): they are ignored by selectDB. Checking \"Overwrite existing data\" before downloading is strongly recommended: it deletes them."

            # Header
            header = D.FlexRow(
                DOM.div("",                 style = header_style_0),
                DOM.div(D.Text("Name"),     style = header_name_style),
                DOM.div(D.Text("Paradigm"), style = header_style_1),
                DOM.div(D.Text("Trials"),   style = header_style_1),
                DOM.div(D.Text("Classes"),  style = header_style_2),
                DOM.div(D.Text("Size"),     style = header_style_1),
                DOM.div(D.Text("Status"),   style = header_style_2),
                style = table_header_style
            )

            # Rows
            rows = [ D.FlexRow(
                        DOM.div(Bonito.Checkbox(selected[db.name], Dict{Symbol, Any}()), style = rows_style_0),
                        DOM.div(D.Text(db.name),                  style = rows_name_style),
                        DOM.div(D.Text(db.paradigm),              style = rows_style_1),
                        DOM.div(D.Text(string(db.minTrials)),     style = rows_style_1),
                        DOM.div(D.Text(join(db.classes, ", ")),   style = rows_style_2),
                        DOM.div(D.Text(isnothing(_size(fs, db)) ? "–" : _fmtSize(_size(fs, db))), style = rows_style_1),
                        DOM.div(
                            DOM.span(status[db.name]),
                            DOM.progress(; value = progress[db.name], max = 1, style = row_progress_style,
                                           hidden = map(s -> !startswith(s, "⬇"), status[db.name])),
                            style = rows_style_2),
                        style = table_rows_style
                    ) for db ∈ dbs ]

            # Combine header + rows with spacing
            D.FlexCol(header, rows...; style = table_style)
        end


        return DOM.div( D.FlexCol(
            DOM.br(),
            D.Title(" 📥 FIIBCIcorpus GUI: download the FII BCI Corpus", style = title_style),
            DOM.br(),
            D.FlexRow(
                D.Card(D.FlexCol(D.Title("Database options"), dropdown, mintrials, checkbox_widgets,
                                 "Destination folder: ", DOM.div(destination; style = path_style), path_button,
                                 overwrite_checkbox, DOM.div(oldMessage; style = warning_style),
                                 DOM.div(versionMessage; style = warning_style),
                                 download_button, DOM.div(message; style = message_style))),
                D.Card(D.FlexCol(D.Title("Selected Databases "),
                                 DOM.div(selectionSummary),
                                 DOM.div(DOM.progress(; value = totalProgress, max = 1, style = total_progress_style),
                                         DOM.div(totalText; style = message_style);
                                         hidden = map(t -> isempty(t), totalText)),
                                 displayList)),
        )))
    end
end

# Downloads and extracts all zip archives of a Zenodo record URL into a local destination.
function _downloadDB(url::String, dest::String = homedir(); nDownloads::Int = 4)

    if !isurl(url)
        error("FIIBCIcorpus.DownloadFII, function downloadDB: Invalid URL format: $url")
    end

    ## Transform the Zenodo url to JSON format
    if occursin("https://zenodo.org", url)
        url = replace(url, "https://zenodo.org" => "https://zenodo.org/api")
    else
        error("FIIBCIcorpus.DownloadFII, function downloadDB: URL must be a Zenodo record")
    end

    ## Check the directory
    if !isdir(dest)
        error("FIIBCIcorpus.DownloadFII, function downloadDB: invalid directory")
    end

    ## Check if the url is reachable
    resp = HTTP.get(url)
    if resp.status != 200
        error("FIIBCIcorpus.DownloadFII, function downloadDB: URL not reachable (status $(resp.status))")
    end

    meta = JSON.parse(String(resp.body))

    # a record may also hold other files (e.g., documentation), which are not databases
    isZip(file) = endswith(file["key"], ".zip")
    others = [file["key"] for file ∈ meta["files"] if !isZip(file)]
    isempty(others) || @info "The following files are not zip archives and are not downloaded: $(join(others, ", "))"

    # the version of the archives is recorded in `dest` (see `_runJobs!`)
    jobs = [_Job(replace(file["key"], r"\.zip$" => ""), file["links"]["self"], dest, file["size"], _version(meta, file))
            for file ∈ meta["files"] if isZip(file)]

    @info "Starting the download of the FII BCI Corpus"
    _runJobs!(jobs; nDownloads)
    println("Please make sure you have downloaded the databases for all paradigms you are interested in.")
    return nothing
end

# Sequentially downloads multiple Zenodo URLs, skipping those that fail.
function _downloadDB(urls::Vector{String}, dest::String = homedir(); nDownloads::Int = 4)
    for url in urls
        try
            downloadDB(url, dest; nDownloads)
        catch e
            @warn "FIIBCIcorpus.DownloadFII, function downloadDB: download failed for $url — skipping. Error: $e"
        end
    end
end
