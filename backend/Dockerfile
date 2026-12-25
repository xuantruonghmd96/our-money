FROM mcr.microsoft.com/dotnet/sdk:10.0.400 AS build
WORKDIR /src

COPY global.json ./
COPY backend/.config/dotnet-tools.json backend/.config/
RUN dotnet tool restore --tool-manifest backend/.config/dotnet-tools.json
COPY backend/src/OurMoney.Api/OurMoney.Api.csproj backend/src/OurMoney.Api/packages.lock.json backend/src/OurMoney.Api/
RUN dotnet restore backend/src/OurMoney.Api/OurMoney.Api.csproj --locked-mode

COPY backend/src/OurMoney.Api/ backend/src/OurMoney.Api/
COPY shared/icons/catalog.json shared/icons/catalog.json
COPY shared/currency-minor-units.json shared/currency-minor-units.json
COPY shared/openapi/our-money.yaml shared/openapi/our-money.yaml
RUN dotnet publish backend/src/OurMoney.Api/OurMoney.Api.csproj --configuration Release --no-restore --output /app

WORKDIR /src/backend
RUN dotnet ef migrations bundle --project src/OurMoney.Api --configuration Release --output /app/migrate

FROM mcr.microsoft.com/dotnet/aspnet:10.0.11
WORKDIR /app
COPY --from=build /app ./
ENV ASPNETCORE_HTTP_PORTS=10000
EXPOSE 10000
USER $APP_UID
ENTRYPOINT ["/bin/sh", "-ec", ": \"${ConnectionStrings__OurMoney:?Set ConnectionStrings__OurMoney before starting the container}\"; ./migrate; exec dotnet OurMoney.Api.dll"]
