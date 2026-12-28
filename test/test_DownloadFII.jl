println("\x1b[95m", "\nTesting module FIIBCIcorpus.DownloadFII.jl...", "\x1b[0m")

# All tests are offline: the download engine is tested on local zip archives served as `file://` URLs,
# and every other code path tested here returns or throws before any HTTP request.

const DF = FIIBCIcorpus.DownloadFII

# Run `f` with the homedir redirected to `dir`
# (libuv reads USERPROFILE on Windows and HOME elsewhere)
withHome(f, dir) = withenv(f, "USERPROFILE" => dir, "HOME" => dir)

fileURL(path) = "file:///" * replace(lstrip(replace(path, '\\' => '/'), '/'), " " => "%20", "(" => "%28", ")" => "%29")

# Write a zip archive holding `files` (relative path => content)
function writeZip(zippath, files)
    w = DF.ZipFile.Writer(zippath)
    for (name, content) ∈ files
        f = DF.ZipFile.addfile(w, name; method = DF.ZipFile.Deflate)
        write(f, content)
    end
    close(w)
end

# Read all files of a folder as relative path => content
function readTree(dir)
    tree = Dict{String, String}()
    for (root, _, files) ∈ walkdir(dir), f ∈ files
        tree[replace(relpath(joinpath(root, f), dir), '\\' => '/')] = read(joinpath(root, f), String)
    end
    return tree
end


@testset "DB catalog" begin
    @test length(DF.DB_CATALOG) == 41
    @test count(db -> db.paradigm == :MI, DF.DB_CATALOG) == 17
    @test count(db -> db.paradigm == :P300, DF.DB_CATALOG) == 24
    @test allunique(db.name for db ∈ DF.DB_CATALOG)
    @test allunique(db.oldName for db ∈ DF.DB_CATALOG)
    # names are `Database-Subset`, the database name holds no '-'
    @test all(db -> occursin(r"^[A-Za-z0-9_]+-.+$", db.name), DF.DB_CATALOG)
    @test "SPSM2025-None" ∈ [db.name for db ∈ DF.DB_CATALOG]
    # minimum number of trials per class of the December 2026 version of the corpus
    minTrials = Dict(db.name => db.minTrials for db ∈ DF.DB_CATALOG)
    @test minTrials["BNCI2015003-Train"] == minTrials["BNCI2015003-Test"] == 150
    @test all(minTrials[db.name] == 18 for db ∈ DF.DB_CATALOG if startswith(db.name, "EPFLP300-"))
    @test DF.MI_RECORD == "https://zenodo.org/api/records/17305329/versions/latest"
    @test DF.P300_RECORD == "https://zenodo.org/api/records/17250465/versions/latest"
    # class labels are the standardized labels of `Eegle.readNY`
    @test all(db -> db.classes ⊆ (db.paradigm == :MI ? DF.MI_CLASSES : DF.P300_CLASSES), DF.DB_CATALOG)
end


@testset "filterDB" begin
    @test DF.filterDB() == DF.DB_CATALOG
    @test length(DF.filterDB(:MI)) == 17
    @test length(DF.filterDB(:P300)) == 24

    # all requested classes must be present
    dbs = DF.filterDB(:MI; classes = ["left_hand", "right_hand", "feet"])
    @test Set(db.name for db ∈ dbs) == Set(["BNCI2014001-None", "Schirrmeister2017-None", "Weibo2014-None", "Zhou2016-None"])
    dbs = DF.filterDB(:MI; classes = ["left_hand", "right_hand", "rest"])
    @test Set(db.name for db ∈ dbs) == Set(["PhysionetMI-Task 2", "Schirrmeister2017-None", "SPSM2025-None", "Weibo2014-None"])

    # minTrials is inclusive
    dbs = DF.filterDB(:MI; minTrials = 120)
    @test Set(db.name for db ∈ dbs) == Set(["GrosseWentrup2009-None", "Schirrmeister2017-None"])

    @test isempty(DF.filterDB(:P300; minTrials = 1000))
end


@testset "downloadDB argument checks" begin
    @test_throws ErrorException downloadDB("not a url")
    @test_throws ErrorException downloadDB("https://example.com/records/17305329")
    @test_throws ErrorException downloadDB("https://zenodo.org/records/17305329", joinpath(mktempdir(), "missing"))

    # several records: failures are reported as warnings and skipped
    @test_logs (:warn,) (:warn,) downloadDB(["not a url", "https://example.com/records/1"], mktempdir())
end


# Display keeping the objects it receives, instead of showing them
struct TestDisplay <: AbstractDisplay
    shown::Vector{Any}
end
Base.display(d::TestDisplay, x) = (push!(d.shown, x); nothing)

@testset "downloadDB GUI" begin
    @test DF._downloadDB() isa DF.Bonito.App
    # the GUI is displayed by `downloadDB` itself (e.g., when called in a function or with a final semicolon)
    d = TestDisplay([])
    pushdisplay(d)
    try
        @test downloadDB() === nothing
        @test downloadDB(; nDownloads = 2) === nothing
    finally
        popdisplay(d)
    end
    @test length(d.shown) == 2 && all(x -> x isa DF.Bonito.App, d.shown)
end


@testset "_extract" begin
    src = mktempdir()
    content = Dict("DB1/subject_01/session_01.txt" => "a", "DB1/subject_01/session_01.yml" => "b")

    # archive with a top folder named as the database: extracted as is
    writeZip(joinpath(src, "DB1.zip"), content)
    dest = mktempdir()
    DF._extract(joinpath(src, "DB1.zip"), dest, "DB1")
    @test readTree(dest) == content

    # archive without top folder: extracted in a folder named as the database
    writeZip(joinpath(src, "DB2.zip"), Dict("s1.txt" => "c", "sub/s2.txt" => "d"))
    dest = mktempdir()
    DF._extract(joinpath(src, "DB2.zip"), dest, "DB2")
    @test readTree(dest) == Dict("DB2/s1.txt" => "c", "DB2/sub/s2.txt" => "d")

    # names of the corpus with spaces, parentheses and several '-'
    for name ∈ ("Cattan2019-Personal Computer (PC)", "bi2013a-Non Adaptative - Online")
        content = Dict("$name/subject_01_session_01.yml" => "a", "$name/discarded/subject_02_session_01.yml" => "b",
                       "$name/LICENSE.txt" => "c")
        writeZip(joinpath(src, name * ".zip"), content)
        dest = mktempdir()
        DF._extract(joinpath(src, name * ".zip"), dest, name)
        @test readTree(dest) == content
    end
end


@testset "_oldFolders" begin
    dir = mktempdir()
    @test isempty(DF._oldFolders(joinpath(dir, "missing")))
    for f ∈ ("Cho2017", "Cattan-PC", "Cho2017-None", "BNCI2014002-Train", "licenses", "Other")
        mkpath(joinpath(dir, f))
    end
    write(joinpath(dir, "AlexMI"), "a file, not a folder")
    # names kept in the current version (BNCI2014002-Train) are not old folders
    @test Set(basename.(DF._oldFolders(dir))) == Set(["Cho2017", "Cattan-PC"])
end


@testset "_runJobs! without network" begin
    src = mktempdir()
    contents = Dict(
        "DB$i" => Dict("DB$i/subject_0$j/data.txt" => "database $i, subject $j " ^ 1000 for j ∈ 1:3)
        for i ∈ 1:6)
    # a name with spaces and parentheses, downloaded through a percent-encoded URL
    spaced = "Cattan2019-Personal Computer (PC)"
    contents[spaced] = Dict("$spaced/subject_01_session_01.yml" => "spaced " ^ 1000)
    for (name, files) ∈ contents
        writeZip(joinpath(src, name * ".zip"), files)
    end
    write(joinpath(src, "Corrupt.zip"), "this is not a zip archive")

    dest = mktempdir()

    # a database present already is skipped and not modified
    mkpath(joinpath(dest, "DB6"))
    write(joinpath(dest, "DB6", "keep.txt"), "untouched")

    # a zip left by an interrupted download is removed
    write(joinpath(dest, "DB1.zip"), "partial")

    jobs = [DF._Job(name, fileURL(joinpath(src, name * ".zip")), dest) for name ∈ sort(collect(keys(contents)))]
    push!(jobs, DF._Job("Missing", fileURL(joinpath(src, "Missing.zip")), dest))  # download fails
    push!(jobs, DF._Job("Corrupt", fileURL(joinpath(src, "Corrupt.zip")), dest))  # extraction fails

    # more jobs than concurrent downloads, to exercise the semaphore
    DF._runJobs!(jobs; nDownloads = 2)

    status = Dict(j.name => j.status[] for j ∈ jobs)
    @test all(status["DB$i"] == DF._DONE for i ∈ 1:5)
    @test status[spaced] == DF._DONE
    @test readTree(joinpath(dest, spaced)) == Dict("subject_01_session_01.yml" => "spaced " ^ 1000)
    @test status["DB6"] == DF._SKIPPED
    @test status["Missing"] == DF._FAILED
    @test status["Corrupt"] == DF._FAILED

    # extracted data equal the archives, zip archives removed
    for i ∈ 1:5
        @test readTree(joinpath(dest, "DB$i")) == Dict(replace(k, "DB$i/" => "") => v for (k, v) ∈ contents["DB$i"])
        @test !isfile(joinpath(dest, "DB$i.zip"))
    end
    @test readTree(joinpath(dest, "DB6")) == Dict("keep.txt" => "untouched")

    # failed databases leave nothing behind, so that they are downloaded again next time
    @test !ispath(joinpath(dest, "Missing")) && !ispath(joinpath(dest, "Missing.zip"))
    @test !ispath(joinpath(dest, "Corrupt")) && !ispath(joinpath(dest, "Corrupt.zip"))

    # downloaded bytes equal the size of the archives
    @test all(j.nowB[] == filesize(joinpath(src, j.name * ".zip")) for j ∈ jobs if j.status[] == DF._DONE)

    frac, txt = DF._progress(jobs)
    @test frac ≈ 1.0
    @test occursin("6 of 8 databases done, 2 failed", txt)

    # nothing to download
    @test DF._runJobs!(DF._Job[]) == DF._Job[]
    again = [DF._Job(j.name, j.url, dest) for j ∈ jobs if j.status[] == DF._DONE]
    DF._runJobs!(again)
    @test all(j.status[] == DF._SKIPPED for j ∈ again)
end


@testset "versions of the databases" begin
    v(record, md5) = (record = record, published = "2026-12-02", md5 = md5)

    # version of an archive read from a Zenodo record version (parsed JSON)
    r = Dict("id" => 24752686, "metadata" => Dict("publication_date" => "2026-12-02"))
    @test DF._version(r, Dict("checksum" => "md5:abc123")) == v(24752686, "abc123")

    # version file: round trip, missing or unreadable file
    dir = mktempdir()
    @test isempty(DF._readVersions(dir))
    versions = Dict("A-None" => v(1, "a"), "B-Train" => v(1, "b"))
    DF._writeVersions(dir, versions)
    @test DF._readVersions(dir) == versions
    bad = mktempdir()
    write(joinpath(bad, DF.VERSION_FILE), "not json")
    @test (@test_logs (:warn, r"cannot be read") DF._readVersions(bad)) == Dict{String, DF._Version}()

    # state of each database: present databases are compared with the latest versions by md5
    foreach(n -> mkpath(joinpath(dir, n)), ("A-None", "B-Train", "C-None", "D-None"))
    here = DF._readVersions(dir)
    latest = Dict("A-None" => v(2, "a"), "B-Train" => v(2, "b2"))
    @test DF._dbState(dir, "A-None", here, latest) == :uptodate   # same archive in the new record version
    @test DF._dbState(dir, "B-Train", here, latest) == :outdated
    @test DF._dbState(dir, "C-None", here, latest) == :unknown    # downloaded before the versions were recorded
    @test DF._dbState(dir, "E-None", here, latest) == :absent
    @test DF._dbState(dir, "A-None", here, Dict{String, DF._Version}()) == :present  # Zenodo not reachable
    @test DF._stateText.((:absent, :uptodate, :present, :outdated, :unknown)) ==
          ("", "✓ (present)", "✓ (present)", "⚠️ new version", "✓ (version unknown)")

    msg = DF._versionMessage(dir, ["A-None", "B-Train", "C-None", "E-None"], here, latest; update = "UPDATE")
    @test occursin("new version of the following databases of the FII BCI corpus is available: B-Train. UPDATE", msg)
    @test occursin("version of the following databases of the FII BCI corpus is unknown, since they have been downloaded before their version was recorded: C-None.", msg)
    @test DF._versionMessage(dir, ["A-None", "E-None"], here, latest; update = "") === nothing

    # only the outdated folders are removed
    @test DF._removeOutdated!(dir, ["A-None", "B-Train", "C-None"], latest) == ["B-Train"]
    @test !isdir(joinpath(dir, "B-Train")) && isdir(joinpath(dir, "A-None")) && isdir(joinpath(dir, "C-None"))

    # selectDB check: only the databases of the corpus, once per folder and Julia session; Zenodo is not queried
    # when no version has been recorded for them
    corpus = mktempdir()
    foreach(n -> mkpath(joinpath(corpus, n)), ("AlexMI-None", "MyDB"))
    @test occursin("unknown, since they have been downloaded before their version was recorded: AlexMI-None.",
                   DF._checkVersions(corpus, :MI, ["AlexMI-None", "MyDB"]))
    @test DF._checkVersions(corpus, :MI, ["AlexMI-None", "MyDB"]) === nothing
    @test DF._checkVersions(mktempdir(), :MI, ["MyDB"]) === nothing
end


@testset "_runJobs! records the versions" begin
    src, dest = mktempdir(), mktempdir()
    for name ∈ ("DB1", "DB2")
        writeZip(joinpath(src, name * ".zip"), Dict("$name/data.txt" => name))
    end
    v(md5) = (record = 2, published = "2026-12-02", md5 = md5)
    # a version recorded by a previous download is kept
    DF._writeVersions(dest, Dict("DB0" => (record = 1, published = "2026-07-29", md5 = "m0")))
    jobs = [DF._Job("DB1", fileURL(joinpath(src, "DB1.zip")), dest, 0, v("m1")),
            DF._Job("DB2", fileURL(joinpath(src, "DB2.zip")), dest),                       # version unknown
            DF._Job("Missing", fileURL(joinpath(src, "Missing.zip")), dest, 0, v("m3"))]  # download fails
    DF._runJobs!(jobs; verbose = false)
    @test DF._readVersions(dest) == Dict("DB0" => (record = 1, published = "2026-07-29", md5 = "m0"), "DB1" => v("m1"))

    # a later download in the same folder adds its versions, also after the file has been read (as the GUI does):
    # with JSON 0.21, `JSON.parsefile` memory-mapped the file, which on Windows could then not be written
    writeZip(joinpath(src, "DB3.zip"), Dict("DB3/data.txt" => "DB3"))
    DF._readVersions(dest)
    later = [DF._Job("DB3", fileURL(joinpath(src, "DB3.zip")), dest, 0, v("m3"))]
    DF._runJobs!(later; verbose = false)
    @test later[1].status[] == DF._DONE
    @test DF._readVersions(dest)["DB3"] == v("m3") && haskey(DF._readVersions(dest), "DB1")
end


@testset "_runJobs! resumes interrupted downloads" begin
    # local HTTP server: the transfer of `cut.zip` is cut by the server twice (as Zenodo does with large archives
    # downloaded concurrently) and resumed with range requests; `missing.zip` does not exist (404, not retried)
    src, dest = mktempdir(), mktempdir()
    content = Dict("Cut-None/data.bin" => String(rand(UInt8, 300_000)))
    writeZip(joinpath(src, "cut.zip"), content)
    data = read(joinpath(src, "cut.zip"))
    N = length(data)
    requests = String[]
    HTTP = DF.HTTP
    server = HTTP.listen!("127.0.0.1", 0) do http
        range = HTTP.header(http.message, "Range", "")
        push!(requests, range)
        if !endswith(http.message.target, "cut.zip")
            HTTP.setstatus(http, 404); HTTP.startwrite(http); write(http, "not found")
            return
        end
        offset = isempty(range) ? 0 : parse(Int, match(r"bytes=(\d+)-", range)[1])
        HTTP.setstatus(http, isempty(range) ? 200 : 206)
        HTTP.setheader(http, "Content-Length" => string(N - offset))
        isempty(range) || HTTP.setheader(http, "Content-Range" => "bytes $offset-$(N - 1)/$N")
        HTTP.startwrite(http)
        # the first two transfers stop after a third of the archive
        stop = length(requests) ≤ 2 ? min(offset + N ÷ 3, N) : N
        write(http, data[offset+1:stop])
        stop < N && error("connection closed by the test server")
    end
    url = "http://127.0.0.1:$(HTTP.port(server))"
    try
        jobs = [DF._Job("Cut-None", "$url/cut.zip", dest, N), DF._Job("Missing-None", "$url/missing.zip", dest, 10)]
        DF._runJobs!(jobs; verbose = false, nDownloads = 1)
        @test jobs[1].status[] == DF._DONE
        @test readTree(joinpath(dest, "Cut-None")) == Dict("data.bin" => content["Cut-None/data.bin"])
        @test jobs[1].nowB[] == N
        # 3 transfers: the whole archive, then 2 resumed from where the previous one stopped
        cutRequests = requests[1:3]
        @test cutRequests[1] == "" && cutRequests[2] == "bytes=$(N ÷ 3)-" && cutRequests[3] == "bytes=$(2(N ÷ 3))-"
        # a missing archive fails at once, without retry, and leaves nothing behind
        @test jobs[2].status[] == DF._FAILED
        @test length(requests) == 4
        @test !ispath(joinpath(dest, "Missing-None.zip")) && !ispath(joinpath(dest, "Missing-None"))
    finally
        close(server)
    end
end


@testset "_readRecord" begin
    # reader failing `n` times (as when Zenodo interrupts the request), then returning one archive
    calls = Bool[]
    v = (record = 1, published = "2026-12-02", md5 = "a")
    reader(n) = (paradigms; verbose) -> (push!(calls, verbose); length(calls) ≤ n ? Dict() : Dict((only(paradigms), "A") => v))
    @test haskey(DF._readRecord(:MI; retries = 3, delay = 0, read = reader(2)), (:MI, "A"))
    @test calls == [false, false, false] # the failures are not warned if a later attempt succeeds
    empty!(calls)
    @test isempty(DF._readRecord(:MI; retries = 2, delay = 0, read = reader(10)))
    @test calls == [false, false, true]  # warned once
    @test DF._recordText(:read) == "" && all(!isempty, DF._recordText.((:reading, :failed)))
end


@testset "_statusText and _fmtSize" begin
    job = DF._Job("DB", "file:///DB.zip", mktempdir(), 200)
    @test DF._statusText(job) == "queued"
    job.status[] = DF._DOWNLOADING; job.nowB[] = 50
    @test DF._statusText(job) == "⬇ 25%"
    job.status[] = DF._FAILED
    @test DF._statusText(job) == "✗ failed"
    # the bytes of failed jobs are not counted in the total progress
    done = DF._Job("A", "file:///A.zip", mktempdir(), 100)
    done.status[] = DF._DONE; done.nowB[] = 100
    @test DF._progress([done, job])[1] ≈ 1.0
    @test occursin("1 of 2 databases done, 1 failed", DF._progress([done, job])[2])

    @test DF._fmtSize(60_492_453) == "60.5 MB"
    @test DF._fmtSize(2_500_000_000) == "2.5 GB"
end


@testset "_updateGUI!" begin
    # the licenses job has no row in the table, but counts in the total progress
    jobs = [DF._Job("AlexMI-None", "", "", 100), DF._Job(DF.LICENSES, "", "", 100)]
    jobs[1].status[] = DF._DONE; jobs[1].nowB[] = 100
    jobs[2].status[] = DF._DOWNLOADING; jobs[2].nowB[] = 50

    status   = Dict("AlexMI-None" => DF.Bonito.Observable(""))
    progress = Dict("AlexMI-None" => DF.Bonito.Observable(0.0))
    totalProgress, totalText = DF.Bonito.Observable(0.0), DF.Bonito.Observable("")
    DF._updateGUI!(jobs, status, progress, totalProgress, totalText)

    @test status["AlexMI-None"][] == "✓"
    @test progress["AlexMI-None"][] == 1.0
    @test totalProgress[] ≈ 0.75
    # the licenses archive is not counted as a database
    @test occursin("1 of 1 databases done", totalText[])

    # nor when it fails
    jobs[2].status[] = DF._FAILED
    @test endswith(DF._progress(jobs)[2], "1 of 1 databases done")
end


# All the tests writing the path of the corpus run in a temporary homedir: the one of the user is never modified.
@testset "_corpusFolder" begin
    root = mktempdir()
    dir(p...) = joinpath(root, p...)
    foreach(mkpath, (dir("A", "MI", "AlexMI-None"), dir("B", "FII_BCI_Corpus", "P300"), dir("C", "FII_BCI_Corpus"),
                     dir("D", "MI"), dir("E", "FII_BCI_Corpus", "FII_BCI_Corpus", "MI")))
    # corpus folder, whatever its name, with or without trailing separator
    @test DF._corpusFolder(dir("A")) == DF._corpusFolder(joinpath(dir("A"), "")) == dir("A")
    @test DF._corpusFolder(dir("B", "FII_BCI_Corpus")) == dir("B", "FII_BCI_Corpus")
    # folder of a paradigm
    @test DF._corpusFolder(dir("A", "MI")) == dir("A")
    # folder holding the corpus folder, or where it is to be created
    @test DF._corpusFolder(dir("B")) == dir("B", "FII_BCI_Corpus")
    @test DF._corpusFolder(dir("new")) == dir("new", "FII_BCI_Corpus")
    # an empty folder FII_BCI_Corpus is not nested in another one
    @test DF._corpusFolder(dir("C", "FII_BCI_Corpus")) == dir("C", "FII_BCI_Corpus")
    # folder named as a paradigm, but without databases of the corpus
    @test DF._corpusFolder(dir("D", "MI")) == dir("D", "MI", "FII_BCI_Corpus")
    # corpus folder nested by the versions of the GUI earlier than 0.2.0
    @test DF._corpusFolder(dir("E", "FII_BCI_Corpus")) == dir("E", "FII_BCI_Corpus", "FII_BCI_Corpus")
end


@testset "registerCorpus and dirCorpus" begin
    home, elsewhere = mktempdir(), mktempdir()
    withHome(home) do
        @test homedir() == home
        # not found: warning giving the two choices
        @test_logs (:warn, r"no folder.*registerCorpus\(path\).*downloadDB\(\)"s) @test dirCorpus() === nothing

        # nothing registered: folder of the homedir, where the previous versions of the package looked for the corpus
        old = mkpath(joinpath(home, "FII_BCI_Corpus"))
        @test dirCorpus() == old
        @test !isfile(DF._configFile())

        # registered folder, with spaces and non-ASCII characters
        dir = joinpath(elsewhere, "Documents", "My Data", "Données EEG", "FII_BCI_Corpus")
        mkpath(joinpath(dir, "MI", "AlexMI-None"))
        @test (@test_logs (:info, r"is registered") registerCorpus(dir)) == dir
        @test dirCorpus() == dir
        @test DF._configFile() == joinpath(home, ".FIIBCIcorpus.json")
        @test DF.JSON.parse(read(DF._configFile(), String))["corpus"] == dir

        # a folder that does not hold the corpus is rejected and the registered one is kept
        @test_throws ArgumentError registerCorpus(elsewhere)
        @test_throws ArgumentError registerCorpus(joinpath(elsewhere, "missing"))
        @test dirCorpus() == dir

        # a new folder replaces the previous one
        other = joinpath(elsewhere, "My corpus")
        mkpath(joinpath(other, "P300"))
        @test_logs (:info, r"It replaces") registerCorpus(other)
        @test dirCorpus() == other

        # registered folder not available: no silent fallback to the homedir, the path is kept
        mv(other, other * " moved")
        @test_logs (:warn, r"does not exist.*My corpus"s) @test dirCorpus() === nothing
        mv(other * " moved", other)
        @test dirCorpus() == other

        # unreadable files are ignored
        for content ∈ ("not json", "{}", "[]", "")
            write(DF._configFile(), content)
            @test_logs (:warn, r"cannot be read") @test dirCorpus() == old
        end
    end
end


@testset "_registerDownload" begin
    home, dest = mktempdir(), mktempdir()
    mkpath(joinpath(dest, "MI", "AlexMI-None"))
    job(name, status) = (j = DF._Job(name, "", ""); j.status[] = status; j)
    withHome(home) do
        # nothing is registered if no database has been downloaded
        @test DF._registerDownload(dest, [job("AlexMI-None", DF._FAILED), job(DF.LICENSES, DF._DONE)]) == ""
        @test !isfile(DF._configFile())
        for status ∈ (DF._DONE, DF._SKIPPED)
            rm(DF._configFile(); force = true)
            @test occursin(dest, DF._registerDownload(dest, [job("AlexMI-None", status)]))
            @test dirCorpus() == dest
        end
        # a failure is reported without error
        rm(DF._configFile()); mkpath(DF._configFile())
        @test_logs (:warn, r"could not be registered") @test occursin("⚠️", DF._registerDownload(dest, [job("AlexMI-None", DF._DONE)]))
    end
end


@testset "the registered folder is found by another Julia process" begin
    home, dest = mktempdir(), mktempdir()
    mkpath(joinpath(dest, "MI", "AlexMI-None"))
    withHome(() -> registerCorpus(dest), home)
    # the depot and the environment are in the homedir by default: they are passed explicitly
    env = ["USERPROFILE" => home, "HOME" => home, "JULIA_DEPOT_PATH" => join(DEPOT_PATH, Sys.iswindows() ? ';' : ':'),
           "JULIA_LOAD_PATH" => join(Base.load_path(), Sys.iswindows() ? ';' : ':')]
    julia(args...) = addenv(`$(Base.julia_cmd()) --startup-file=no $args`, env...)
    @test read(julia("-e", "using FIIBCIcorpus; print(dirCorpus())"), String) == dest

    # loading the package warns if the corpus is not found, in interactive sessions only
    rm(joinpath(home, ".FIIBCIcorpus.json"))
    stderrOf(cmd) = (io = IOBuffer(); run(pipeline(cmd; stdout = devnull, stderr = io)); String(take!(io)))
    @test !occursin("registerCorpus(path)", stderrOf(julia("-e", "using FIIBCIcorpus")))
    @test occursin("registerCorpus(path)", stderrOf(julia("-i", "-e", "using FIIBCIcorpus; exit()")))
end
