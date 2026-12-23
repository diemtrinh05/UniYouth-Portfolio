FROM mcr.microsoft.com/dotnet/sdk:8.0-bookworm-slim AS build
WORKDIR /src
COPY UniYouth.Admin/UniYouth.Admin.csproj UniYouth.Admin/
RUN dotnet restore UniYouth.Admin/UniYouth.Admin.csproj
COPY UniYouth.Admin/ UniYouth.Admin/
RUN dotnet publish UniYouth.Admin/UniYouth.Admin.csproj -c Release --no-restore -o /out
WORKDIR /out
RUN mkdir -p wwwroot/lib/jquery/dist wwwroot/lib/jquery-validation/dist \
    && curl -fsSL --retry 3 https://code.jquery.com/jquery-3.7.1.min.js -o wwwroot/lib/jquery/dist/jquery.min.js \
    && curl -fsSL --retry 3 https://cdn.jsdelivr.net/npm/jquery-validation@1.19.5/dist/jquery.validate.min.js -o wwwroot/lib/jquery-validation/dist/jquery.validate.min.js \
    && printf '%s\n' \
       'fc9a93dd241f6b045cbff0481cf4e1901becd0e12fb45166a8f17f95823f0b1a  wwwroot/lib/jquery/dist/jquery.min.js' \
       '270524b0d27afd1d3b6622d1a176c678daed94564c143297e217a63e21ce9820  wwwroot/lib/jquery-validation/dist/jquery.validate.min.js' \
       | sha256sum -c -

FROM mcr.microsoft.com/dotnet/aspnet:8.0-bookworm-slim
WORKDIR /app
COPY --from=build /out/ ./
RUN install -d -o app -g app /home/app/.aspnet/DataProtection-Keys
USER app
EXPOSE 8080
ENTRYPOINT ["dotnet", "UniYouth.Admin.dll"]
