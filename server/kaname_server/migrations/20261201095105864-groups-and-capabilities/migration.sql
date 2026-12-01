BEGIN;

--
-- ACTION CREATE TABLE
--
CREATE TABLE "access_group" (
    "id" bigserial PRIMARY KEY,
    "label" text NOT NULL,
    "systemKey" text,
    "archivedAt" timestamp without time zone
);

-- Indexes
CREATE UNIQUE INDEX "access_group__systemKey__unique_idx" ON "access_group" USING btree ("systemKey");

--
-- ACTION CREATE TABLE
--
CREATE TABLE "access_group_grant" (
    "id" bigserial PRIMARY KEY,
    "groupId" bigint NOT NULL,
    "capabilityId" text NOT NULL
);

-- Indexes
CREATE UNIQUE INDEX "access_group_grant_unique" ON "access_group_grant" USING btree ("groupId", "capabilityId");

--
-- ACTION CREATE TABLE
--
CREATE TABLE "access_group_manager" (
    "id" bigserial PRIMARY KEY,
    "groupId" bigint NOT NULL,
    "accountId" bigint NOT NULL
);

-- Indexes
CREATE UNIQUE INDEX "access_group_manager_unique" ON "access_group_manager" USING btree ("groupId", "accountId");
CREATE INDEX "access_group_manager_account_idx" ON "access_group_manager" USING btree ("accountId", "groupId");

--
-- ACTION CREATE TABLE
--
CREATE TABLE "access_group_member" (
    "id" bigserial PRIMARY KEY,
    "groupId" bigint NOT NULL,
    "accountId" bigint NOT NULL
);

-- Indexes
CREATE UNIQUE INDEX "access_group_member_unique" ON "access_group_member" USING btree ("groupId", "accountId");
CREATE INDEX "access_group_member_account_idx" ON "access_group_member" USING btree ("accountId", "groupId");

--
-- ACTION CREATE FOREIGN KEY
--
ALTER TABLE ONLY "access_group_grant"
    ADD CONSTRAINT "access_group_grant_fk_0"
    FOREIGN KEY("groupId")
    REFERENCES "access_group"("id")
    ON DELETE RESTRICT
    ON UPDATE NO ACTION;

--
-- ACTION CREATE FOREIGN KEY
--
ALTER TABLE ONLY "access_group_manager"
    ADD CONSTRAINT "access_group_manager_fk_0"
    FOREIGN KEY("groupId")
    REFERENCES "access_group"("id")
    ON DELETE RESTRICT
    ON UPDATE NO ACTION;
ALTER TABLE ONLY "access_group_manager"
    ADD CONSTRAINT "access_group_manager_fk_1"
    FOREIGN KEY("accountId")
    REFERENCES "member_account"("id")
    ON DELETE RESTRICT
    ON UPDATE NO ACTION;

--
-- ACTION CREATE FOREIGN KEY
--
ALTER TABLE ONLY "access_group_member"
    ADD CONSTRAINT "access_group_member_fk_0"
    FOREIGN KEY("groupId")
    REFERENCES "access_group"("id")
    ON DELETE RESTRICT
    ON UPDATE NO ACTION;
ALTER TABLE ONLY "access_group_member"
    ADD CONSTRAINT "access_group_member_fk_1"
    FOREIGN KEY("accountId")
    REFERENCES "member_account"("id")
    ON DELETE RESTRICT
    ON UPDATE NO ACTION;


--
-- MIGRATION VERSION FOR kaname
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('kaname', '20261201095105864-groups-and-capabilities', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261201095105864-groups-and-capabilities', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod', '20260824182259319', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20260824182259319', "timestamp" = now();


COMMIT;
