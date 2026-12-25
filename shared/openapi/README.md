# API contract

[our-money.yaml](our-money.yaml) defines the API for the Angular and Dart clients.
Update the contract before changing an endpoint. Business endpoints use `/api/v1`.

Run `npm --prefix web run generate:api` from the repository root to regenerate the Angular client. The web lint task checks that the output matches the contract.

To regenerate the Dart client after installing the Flutter dependencies, run the following from `mobile/`. The Android CI job checks the generated client against the contract.

```sh
dart run tool/generate_api.dart
dart format lib/api/client.g.dart
```
