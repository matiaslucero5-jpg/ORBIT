# Validation

## Completed locally

- Backend tests passed, 11 of 11, using Python 3.14 on Windows.
- The live Copernicus search returned Sentinel-2 item S2C_MSIL2A_20261203T134731_N0513_R024_T21HUB_20261203T165244. Its catalog acquisition time was 2026-12-03 13:47:31.025 UTC and its source GSD was 10 m. The preview returned a 28,807-byte JPEG.
- The Swift grammar parser accepted all 22 Swift files without syntax errors. This checks syntax only.
- The Xcode project parsed as an OpenStep property list with 105 objects. The scheme XML, Info.plist, and JSON resources parsed successfully.
- Spanish and English localization files contain the same 110 keys, including the referenced application labels.

## Not verified

This Windows workspace has no Xcode, iOS SDK, or iPhone simulator. Swift type checking, native compilation, XCTest execution, UI behavior, and archive generation were not run. The macOS workflow has not been executed.

Mapbox rendering, Planet access, and PostGIS migrations and queries require external environments that were unavailable. The Planet transport was exercised with test fixtures. No commercial imagery was retrieved. No compiled iOS application or IPA is included.
