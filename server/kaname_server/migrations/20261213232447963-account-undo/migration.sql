BEGIN;

--
-- ACTION ALTER TABLE
--
ALTER TABLE "esi_identity" ADD COLUMN "linkDigest" text;
ALTER TABLE "esi_identity" ADD COLUMN "linkExpiresAt" timestamp without time zone;
--
-- ACTION ALTER TABLE
--
ALTER TABLE "member_account" ADD COLUMN "mainGeneration" bigint NOT NULL DEFAULT 0;

--
-- MIGRATION VERSION FOR kaname
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('kaname', '20261213232447963-account-undo', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261213232447963-account-undo', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod', '20260824182259319', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20260824182259319', "timestamp" = now();


COMMIT;
