```@meta
CurrentModule = FIIBCIcorpus
```

## DownloadFII.jl

This module downloads the databases of the
[FII BCI Corpus](@ref "FII BCI Corpus Overview")
and locates them on disk.

The corpus can be downloaded in any folder. This folder is registered at the end of the download, so that
[`selectDB`](@ref FIIBCIcorpus.Database.selectDB) finds it automatically in all Julia sessions, also after updating Julia or the package.
If you have downloaded the corpus manually or moved its folder, register it with [`registerCorpus`](@ref FIIBCIcorpus.DownloadFII.registerCorpus).

## Methods

|  Function            |           Description             |
|:---------------------|:----------------------------------|
|[`FIIBCIcorpus.DownloadFII.downloadDB`](@ref)    | run a web-based GUI to download the FII BCI corpus |
|[`FIIBCIcorpus.DownloadFII.registerCorpus`](@ref)    | register the folder where the FII BCI corpus is |
|[`FIIBCIcorpus.DownloadFII.dirCorpus`](@ref)     | return the registered folder of the FII BCI corpus |

📖
```@docs
    FIIBCIcorpus.DownloadFII.downloadDB
    FIIBCIcorpus.DownloadFII.registerCorpus
    FIIBCIcorpus.DownloadFII.dirCorpus
```
