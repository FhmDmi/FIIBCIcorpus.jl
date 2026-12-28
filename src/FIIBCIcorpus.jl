module FIIBCIcorpus

using Reexport

# Module REPL text colors
const titleFont     = "\x1b[95m"
const separatorFont = "\x1b[35m"
const defaultFont   = "\x1b[0m"
const greyFont      = "\x1b[90m"

export FIIBCIcorpus

include("FileUtils.jl")         # internal, not re-exported
include("DownloadFII.jl");      @reexport using .DownloadFII
# modules with internal dependencies
include("Database.jl");         @reexport using .Database

# Warn if the FII BCI Corpus is not found. Not in scripts, tests and precompilation, which are not interactive.
function __init__()
    isinteractive() || return nothing
    try
        DownloadFII.dirCorpus()
    catch e # e.g., folder on a network drive that cannot be accessed: the package (and Eegle) must load anyway
        @warn "FIIBCIcorpus: the folder of the FII BCI Corpus cannot be accessed" exception = e
    end
    return nothing
end

end # module
