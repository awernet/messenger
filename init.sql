CREATE TABLE IF NOT EXISTS "Users" (
    "Id" uuid PRIMARY KEY,
    "Email" varchar(256) NOT NULL UNIQUE,
    "PasswordHash" text NOT NULL,
    "Username" varchar(32) NOT NULL UNIQUE,
    "DisplayName" varchar(128) NOT NULL,
    "AvatarUrl" text,
    "EmailVerified" boolean NOT NULL DEFAULT false,
    "EmailVerificationToken" text,
    "IsActive" boolean NOT NULL DEFAULT true,
    "CreatedAt" timestamp NOT NULL DEFAULT now(),
    "UpdatedAt" timestamp NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS "RefreshTokens" (
    "Id" uuid PRIMARY KEY,
    "UserId" uuid NOT NULL REFERENCES "Users"("Id") ON DELETE CASCADE,
    "Token" text NOT NULL,
    "ExpiresAt" timestamp NOT NULL,
    "IsRevoked" boolean NOT NULL DEFAULT false,
    "CreatedAt" timestamp NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS "Chats" (
    "Id" uuid PRIMARY KEY,
    "Type" integer NOT NULL,
    "Name" text,
    "CreatedAt" timestamp NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS "ChatMembers" (
    "ChatId" uuid NOT NULL REFERENCES "Chats"("Id"),
    "UserId" uuid NOT NULL REFERENCES "Users"("Id"),
    "JoinedAt" timestamp NOT NULL DEFAULT now(),
    PRIMARY KEY ("ChatId", "UserId")
);

INSERT INTO "__EFMigrationsHistory" ("MigrationId", "ProductVersion")
VALUES ('20260101000000_InitialCreate', '9.0.0')
ON CONFLICT DO NOTHING;
