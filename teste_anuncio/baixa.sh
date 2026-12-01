#!/bin/bash
set -e
anuncios() {   # <sha256> <endereço> <pasta do xcframework dentro do arquivo> <nome>
    [ -d "$4.xcframework" ] && return 0
    ARQ=$(basename "$2")
    curl -fsSL --retry 4 -o "$ARQ" "$2"
    echo "$1  $ARQ" | shasum -a 256 -c -
    mkdir -p abre_$4
    tar -xf "$ARQ" -C abre_$4
    mv "abre_$4/$3/$4.xcframework" .
    rm -rf "$ARQ" abre_$4
}
anuncios 4e7b93b2dbf65366c96a72a977910b28e582ff1540a588c61ff91278d5fed1f3     https://dl.google.com/dl/cpdc/61ee3d33947a9b56/Google-Mobile-Ads-SDK-13.12.0.tar.gz     Frameworks/GoogleMobileAdsFramework GoogleMobileAds
anuncios c93e88291d7d27afb3abc2c79c37861d9958df8599732e893cb53f476761fd42     https://dl.google.com/dl/cpdc/70c87bb94f697e08/GoogleUserMessagingPlatform-3.1.0.tar.gz     Frameworks/Release UserMessagingPlatform
