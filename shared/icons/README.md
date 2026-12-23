# Built-in icons

The API embeds [catalog.json](catalog.json). Each entry has a stable selection key, a pack, an English label, a local asset filename and an optional design color role. System keys match the category seeds. The web build copies only local files and includes the license notices. Run the web npm scripts after catalog changes.

## Access

Every account can use `basic`, `system`, `banks` and `ewallets` without a grant or purchase. Keep bank and payment logos in the two free brand packs. Only `travel`, `celebrations`, `culture`, `lifestyle` and `finance` support per-account grants.

## Asset sources

- 80 SVGs use [Microsoft Fluent Emoji Flat](https://github.com/microsoft/fluentui-emoji) from [Iconify’s 1.2.6 package](https://www.npmjs.com/package/@iconify-json/fluent-emoji-flat/v/1.2.6). Each includes its original icon name in a comment. The web build includes the [Microsoft MIT license](Fluent-Emoji-LICENSE.txt).
- 45 original SVGs cover additional financial, everyday and Vietnamese holiday illustrations. Render all illustrations directly on a pastel circle using the catalog color role. Keep the source artwork visible at 40 px and 32 px. Avoid masks that flatten the colors.
- Numeric PNG filenames correspond to the BIN in the [VietQR bank directory](https://www.vietqr.io/api-bank/demo). The images use the round PNGs in [the bank list](https://api.vietqr.io/v2/banks), except the standard VCBNeo, VRB and MVAS images. The catalog groups branches under one brand.
- [ShopeePay Vietnam](https://shopeepay.vn/wallet_icon.jpg) supplies the wallet mark. VNPAY uses the brand tile from vnlogos 0.10.0.

Bank and payment marks identify the selected institution. They retain their original colors. Brand rights remain with the respective owners. The [vnlogos MIT license](vnlogos-LICENSE.txt) excludes brand marks. See the [upstream trademark notice](vnlogos-TRADEMARKS.md). Confirm applicable permissions before distributing the app commercially, even though these packs are free.
