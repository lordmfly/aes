# Aes demo workload — ASP.NET sample that can send traces to the Aes Jaeger collector.
FROM mcr.microsoft.com/dotnet/sdk:8.0 AS build
WORKDIR /src
COPY SampleWebApp/*.csproj SampleWebApp/
RUN dotnet restore SampleWebApp/SampleWebApp.csproj
COPY SampleWebApp/ SampleWebApp/
RUN dotnet publish SampleWebApp/SampleWebApp.csproj -c Release -o /app/publish --no-restore

FROM mcr.microsoft.com/dotnet/aspnet:8.0
WORKDIR /app
RUN adduser --disabled-password --gecos "" appsuser && chown -R appsuser /app
USER appsuser
ENV ASPNETCORE_URLS=http://+:8080
EXPOSE 8080
COPY --from=build /app/publish .
ENTRYPOINT ["dotnet", "SampleWebApp.dll"]
