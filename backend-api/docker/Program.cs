using System.Data;
using System.Text;
using System.Text.RegularExpressions;
using Microsoft.Data.SqlClient;

var database = Require("UNIYOUTH_DB_NAME");
if (!Regex.IsMatch(database, @"\A[A-Za-z][A-Za-z0-9_]{0,63}\z") ||
    new[] { "master", "model", "msdb", "tempdb" }.Contains(database, StringComparer.OrdinalIgnoreCase))
{
    throw new InvalidOperationException("UNIYOUTH_DB_NAME must be a dedicated database name with letters, numbers or underscores.");
}

var appPassword = Require("UNIYOUTH_DB_APP_PASSWORD");
if (!Regex.IsMatch(appPassword, @"\A[A-Za-z0-9_\-]{12,100}\z"))
{
    throw new InvalidOperationException("UNIYOUTH_DB_APP_PASSWORD must be 12–100 URL-safe characters. Use docker/setup-env.ps1 to generate it.");
}

var saConnection = new SqlConnectionStringBuilder
{
    DataSource = "sql-server,1433",
    InitialCatalog = "master",
    UserID = "sa",
    Password = Require("MSSQL_SA_PASSWORD"),
    Encrypt = true,
    TrustServerCertificate = true,
    ConnectTimeout = 10
};

await using var master = new SqlConnection(saConnection.ConnectionString);
await master.OpenAsync();
using (var acquireLock = master.CreateCommand())
{
    acquireLock.CommandText = """
        DECLARE @result int;
        EXEC @result = sys.sp_getapplock @Resource = @resource, @LockMode = 'Exclusive',
            @LockOwner = 'Session', @LockTimeout = 20000;
        IF @result < 0 THROW 50000, 'Timed out waiting for local database initialization.', 1;
        """;
    acquireLock.Parameters.Add("@resource", SqlDbType.NVarChar, 255).Value = "uniyouth-compose:" + database;
    await acquireLock.ExecuteNonQueryAsync();
}

using (var exists = master.CreateCommand())
{
    exists.CommandText = "SELECT DB_ID(@name)";
    exists.Parameters.Add("@name", SqlDbType.NVarChar, 128).Value = database;
    if (await exists.ExecuteScalarAsync() is DBNull)
    {
        await Execute(master, $"CREATE DATABASE [{database}];");
    }
}

saConnection.InitialCatalog = database;
await using var connection = new SqlConnection(saConnection.ConnectionString);
await connection.OpenAsync();

using var schemaState = connection.CreateCommand();
schemaState.CommandText = """
    SELECT CASE
        WHEN EXISTS (SELECT 1 FROM sys.extended_properties WHERE class = 0 AND name = N'UniYouthComposeSchemaV4')
            THEN 1
        WHEN EXISTS (SELECT 1 FROM sys.objects WHERE is_ms_shipped = 0 AND type IN ('U', 'V', 'P', 'FN', 'TF', 'IF'))
            THEN 2
        ELSE 0
    END;
    """;
var state = (int)(await schemaState.ExecuteScalarAsync())!;
if (state == 1)
{
    await Execute(connection, await File.ReadAllTextAsync(Path.Combine(AppContext.BaseDirectory, "attendance-corrections.sql")));
    Console.WriteLine("Local schema is already initialized. Existing data was preserved.");
    return;
}

if (state == 2)
{
    throw new InvalidOperationException("The target already contains objects and has no Compose schema marker. Use an empty local database.");
}

var adminHash = HashDemoPassword("UNIYOUTH_DEMO_ADMIN_PASSWORD");
var memberHash = HashDemoPassword("UNIYOUTH_DEMO_MEMBER_PASSWORD");
await Execute(master, $"ALTER DATABASE [{database}] SET COMPATIBILITY_LEVEL = 160;");

using (var createLogin = master.CreateCommand())
{
    createLogin.CommandText = """
        IF SUSER_ID(N'uniyouth_app') IS NULL
        BEGIN
            DECLARE @ddl nvarchar(512) = N'CREATE LOGIN [uniyouth_app] WITH PASSWORD = '
                + QUOTENAME(@password, '''') + N', CHECK_POLICY = ON, CHECK_EXPIRATION = OFF;';
            BEGIN TRY
                EXEC (@ddl);
            END TRY
            BEGIN CATCH
                THROW 50001, 'Could not create the local application login. Check password policy.', 1;
            END CATCH
        END;
        """;
    createLogin.Parameters.Add("@password", SqlDbType.NVarChar, 128).Value = appPassword;
    await createLogin.ExecuteNonQueryAsync();
}

var schema = await File.ReadAllTextAsync(Path.Combine(AppContext.BaseDirectory, "schema-v4.sql"));
await using var transaction = (SqlTransaction)await connection.BeginTransactionAsync();
await Execute(connection, """
    SET XACT_ABORT ON;
    SET ANSI_PADDING ON;
    SET ANSI_WARNINGS ON;
    SET ARITHABORT ON;
    SET CONCAT_NULL_YIELDS_NULL ON;
    SET NUMERIC_ROUNDABORT OFF;
    """, transaction);

foreach (var batch in Regex.Split(schema, @"(?im)^\s*GO[ \t]*\r?$"))
{
    if (!string.IsNullOrWhiteSpace(batch))
    {
        await Execute(connection, batch, transaction);
    }
}

using var seed = connection.CreateCommand();
seed.Transaction = transaction;
seed.CommandText = """
    CREATE USER [uniyouth_app] FOR LOGIN [uniyouth_app];
    ALTER ROLE [db_datareader] ADD MEMBER [uniyouth_app];
    ALTER ROLE [db_datawriter] ADD MEMBER [uniyouth_app];

    INSERT dbo.Roles (RoleName) VALUES (N'Admin'), (N'CanBo'), (N'DoanVien'), (N'HoiVien');
    INSERT dbo.Users (Code, FullName, Email, PasswordHash, Status) VALUES
        (N'LOCALADMIN', N'Local Demo Admin', N'admin@uniyouth.invalid', @adminHash, 1),
        (N'LOCALMEMBER', N'Local Demo Member', N'member@uniyouth.invalid', @memberHash, 1);
    INSERT dbo.UserRoles (UserID, RoleID)
        SELECT u.UserID, r.RoleID FROM dbo.Users AS u CROSS JOIN dbo.Roles AS r
        WHERE (u.Code = N'LOCALADMIN' AND r.RoleName = N'Admin')
            OR (u.Code = N'LOCALMEMBER' AND r.RoleName = N'DoanVien');
    INSERT dbo.Institutes (InstituteName, Status) VALUES (N'Local Demo Institute', 1);
    DECLARE @instituteId int = SCOPE_IDENTITY();
    INSERT dbo.Units (UnitName, UnitType, InstituteID, Status)
        VALUES (N'Local Demo Unit', N'ChiDoan', @instituteId, 1);
    DECLARE @unitId int = SCOPE_IDENTITY();
    INSERT dbo.Positions (PositionCode, PositionName, UnitID, IsActive, SortOrder, CreatedDate, UpdatedDate)
        VALUES (N'LOCAL_DEMO_MEMBER', N'Local Demo Member', @unitId, 1, 1, GETDATE(), GETDATE());
    INSERT dbo.EventType (TypeName, Description) VALUES (N'Demo activity', N'Local synthetic fixture');
    SET IDENTITY_INSERT dbo.NotificationType ON;
    INSERT dbo.NotificationType (TypeID, TypeName) VALUES
        (1, N'EventRegistration'), (2, N'Attendance'), (3, N'EventUpdate'),
        (4, N'EventCancellation'), (5, N'EventReminder'), (6, N'ManualPoints'), (7, N'System');
    SET IDENTITY_INSERT dbo.NotificationType OFF;
    EXEC sys.sp_addextendedproperty @name = N'UniYouthComposeSchemaV4', @value = N'1';
    """;
seed.Parameters.Add("@adminHash", SqlDbType.NVarChar, 255).Value = adminHash;
seed.Parameters.Add("@memberHash", SqlDbType.NVarChar, 255).Value = memberHash;
await seed.ExecuteNonQueryAsync();
await transaction.CommitAsync();
await Execute(connection, await File.ReadAllTextAsync(Path.Combine(AppContext.BaseDirectory, "attendance-corrections.sql")));
Console.WriteLine("Local schema v4 and synthetic accounts initialized successfully.");

static async Task Execute(SqlConnection connection, string text, SqlTransaction? transaction = null)
{
    using var command = connection.CreateCommand();
    command.CommandText = text;
    command.Transaction = transaction;
    command.CommandTimeout = 60;
    await command.ExecuteNonQueryAsync();
}

static string HashDemoPassword(string key)
{
    var value = Require(key);
    if (value.Length < 12 || Encoding.UTF8.GetByteCount(value) > 72)
    {
        throw new InvalidOperationException($"{key} must be at least 12 characters and at most 72 UTF-8 bytes.");
    }
    return BCrypt.Net.BCrypt.HashPassword(value);
}

static string Require(string name) =>
    Environment.GetEnvironmentVariable(name) is { Length: > 0 } value
        ? value
        : throw new InvalidOperationException($"Missing {name}.");
