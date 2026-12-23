BEGIN;

--
-- ACTION CREATE TABLE
--
CREATE TABLE "sharing_policy_version" (
    "id" bigserial PRIMARY KEY,
    "version" bigint NOT NULL,
    "createdAt" timestamp without time zone NOT NULL,
    "source" text NOT NULL,
    "esiRevision" bigint NOT NULL,
    "rules" json NOT NULL
);

-- Indexes
CREATE UNIQUE INDEX "sharing_policy_version__version__unique_idx" ON "sharing_policy_version" USING btree ("version");


--
-- MIGRATION VERSION FOR kaname
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('kaname', '20261222174348134-sharing-policy', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261222174348134-sharing-policy', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod', '20261016112037532', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261016112037532', "timestamp" = now();


COMMIT;
