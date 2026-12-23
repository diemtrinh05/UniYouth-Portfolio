# Third-party and publication rights review

## Upstream project

The local upstream commit is historical commit. The project owner has now confirmed ownership of UniYouth and selected the existing repository for its update. The checked-out project contains no root LICENSE file. The owner approved MIT for project-owned source code; third-party assets, contributors' independent rights and model terms remain subject to review. [GitHub licensing guidance](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/licensing-a-repository).

## Model and assets
- DeepFace v0.0.93 library code has MIT terms. [Pinned license](https://raw.githubusercontent.com/serengil/deepface/v0.0.93/LICENSE).
- Its ArcFace implementation loads pretrained arcface_weights.h5 from the deepface_models release. The exact weight provenance and separate redistribution terms have not been established. [Pinned model implementation](https://raw.githubusercontent.com/serengil/deepface/v0.0.93/deepface/models/facial_recognition/ArcFace.py).
- InsightFace's published model zoo imposes research-use conditions on its distributed pretrained models. The exact relationship between that model zoo and the DeepFace weights used here still requires confirmation. [InsightFace model zoo](https://github.com/deepinsight/insightface/blob/master/python-package/docs/model_zoo.md).
- Local Web static assets retain existing Bootstrap, jQuery, jquery-validation and jquery-validation-unobtrusive license notices under wwwroot/lib. External CDN libraries and Bootstrap Icons need their notices included as appropriate. Flutter Material Icons and default platform fonts come from their respective SDKs. No separately tracked custom .ttf/.otf/.woff font was found.
- The Android/iOS/macOS/Web launcher PNGs are tracked. Their authorship and usage rights were not established. Screenshots captured for the final QA use synthetic demo data.

## Principal dependencies checked
The cached Flutter packages used for QA have local LICENSE files with these observed terms.

| Package | Resolved version | License family |
|---|---|---|
| dio | 5.9.1 | MIT |
| flutter_riverpod | 3.2.1 | MIT |
| flutter_secure_storage | 9.2.4 | BSD-style |
| mobile_scanner | 5.2.3 | BSD-style |
| geolocator | 12.0.0 | MIT |
| firebase_core | 4.4.0 | BSD-style |
| firebase_messaging | 16.1.1 | BSD-style |
| camera | 0.11.4 | BSD-style |
| google_mlkit_face_detection | 0.13.2 | MIT wrapper |
| image | 4.8.0 | MIT |

The final Face image's installed package metadata reports:

| Python package | Version | License metadata |
|---|---|---|
| FastAPI | 0.115.6 | MIT |
| Uvicorn | 0.34.0 | BSD |
| NumPy | 2.1.3 | BSD |
| Pillow | 11.1.0 | MIT-CMU |
| DeepFace | 0.0.93 | MIT |
| TensorFlow / tf-keras | 2.21.0 | Apache |
| RetinaFace | 0.0.19 | MIT |
| opencv-python | 5.1.0.95 | Apache |

The tracked embedded Python archive contains a LICENSE.txt. Its bundled notices and redistribution terms require preservation if redistributed. The final NuGet restore exposed these package metadata entries: EF Core 8.0.22, ASP.NET Core JwtBearer 8.0.22, Swashbuckle 6.6.2 and System.IdentityModel.Tokens.Jwt 8.15.0 declare MIT; Google.Apis.Auth 1.68.0 declares Apache-2.0; BCrypt.Net-Next 4.0.3 references an [MIT license file](https://raw.githubusercontent.com/BcryptNet/bcrypt.net/main/licence.txt). Exact transitive notices still require a complete redistribution inventory for a public binary or image. The review establishes selected observed license families, with full clearance pending.

## Publication decision

Local history remediation is complete; public release and optional model/asset rights remain conditional. The MIT LICENSE applies to project-owned source code. Third-party rights remain separate. See [security review](SECURITY.md) for the biometric/SQL fixture findings.

## Public release preparation

- Upstream origin and the absence of a project license were verified again. The owner approved MIT for project-owned code subject to preserving existing third-party notices. [MIT conditions](https://choosealicense.com/licenses/mit/).
- Five retained Android launcher PNGs match the installed Flutter SDK Android template by SHA-256. The [Flutter SDK license notice](notices/Flutter-SDK-LICENSE.txt) is retained. The non-Android scaffolds and unverified Web favicon are omitted from the review copy. Stock Material icons and platform fonts remain SDK-provided. No separately tracked custom font file was identified.
- Bundled Web library notices, dependency declarations and lockfile are retained. CDN dependencies retain their own terms. A complete transitive notice inventory is needed before distributing binaries or images. The embedded Python archive is omitted.
- Selected final screenshots and the Web demo video use synthetic QA data. Ownership of the underlying application, branding and inherited media still requires confirmation.
- Face model weights are excluded. The clean Compose file isolates Face Service behind the optional face profile. Dependency build passed; exact pretrained weight terms remain unresolved.

See [publication checklist](../PUBLICATION_CHECKLIST.md) for the approval gate.

## License scope

The [MIT LICENSE](../LICENSE) is limited to the source code for which the project owner can grant rights. Third-party software, SDKs, trademarks, library notices and model weights retain their own terms. No pretrained model weights are included in this release.
