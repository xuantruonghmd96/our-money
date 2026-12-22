# API contract

[our-money.yaml](our-money.yaml) defines the API for the Angular and Dart clients.
Update the contract before changing an endpoint. Business endpoints use `/api/v1`.

Run `npm --prefix web run generate:api` from the repository root to regenerate the Angular client. The web lint task checks that the output matches the contract.
