--
-- PostgreSQL database dump
--

-- Dumped from database version 15.13 (Debian 15.13-1.pgdg120+1)
-- Dumped by pg_dump version 18.4

-- Started on 2026-06-19 18:43:42 CEST

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- TOC entry 2 (class 3079 OID 25016)
-- Name: pgcrypto; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA public;


--
-- TOC entry 3425 (class 0 OID 0)
-- Dependencies: 2
-- Name: EXTENSION pgcrypto; Type: COMMENT; Schema: -; Owner: 
--

COMMENT ON EXTENSION pgcrypto IS 'cryptographic functions';


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- TOC entry 215 (class 1259 OID 25053)
-- Name: dtd; Type: TABLE; Schema: public; Owner: anakon
--

CREATE TABLE public.dtd (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    owner_login character varying NOT NULL,
    type character varying NOT NULL,
    input_data character varying NOT NULL,
    state character varying DEFAULT 'CREATED'::character varying NOT NULL,
    created timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    last_modified timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    started timestamp without time zone,
    finished timestamp without time zone
);


ALTER TABLE public.dtd OWNER TO anakon;

--
-- TOC entry 216 (class 1259 OID 25062)
-- Name: dtd_kill_request; Type: TABLE; Schema: public; Owner: anakon
--

CREATE TABLE public.dtd_kill_request (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    dtd_id uuid NOT NULL,
    owner_login character varying NOT NULL,
    created timestamp without time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.dtd_kill_request OWNER TO anakon;

--
-- TOC entry 217 (class 1259 OID 25069)
-- Name: user_account; Type: TABLE; Schema: public; Owner: anakon
--

CREATE TABLE public.user_account (
    login character varying NOT NULL,
    password_hash character varying NOT NULL,
    email character varying NOT NULL,
    name character varying,
    access_rights character varying,
    created timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    last_modified timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    archived boolean DEFAULT false,
    id uuid DEFAULT gen_random_uuid() NOT NULL
);


ALTER TABLE public.user_account OWNER TO anakon;

--
-- TOC entry 218 (class 1259 OID 25078)
-- Name: user_query; Type: TABLE; Schema: public; Owner: anakon
--

CREATE TABLE public.user_query (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid,
    label character varying,
    query text,
    created timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    last_modified timestamp without time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.user_query OWNER TO anakon;



--
-- TOC entry 3263 (class 2606 OID 25087)
-- Name: dtd_kill_request dtd_kill_request_pkey; Type: CONSTRAINT; Schema: public; Owner: anakon
--

ALTER TABLE ONLY public.dtd_kill_request
    ADD CONSTRAINT dtd_kill_request_pkey PRIMARY KEY (id);


--
-- TOC entry 3261 (class 2606 OID 25089)
-- Name: dtd dtd_pkey; Type: CONSTRAINT; Schema: public; Owner: anakon
--

ALTER TABLE ONLY public.dtd
    ADD CONSTRAINT dtd_pkey PRIMARY KEY (id);


--
-- TOC entry 3265 (class 2606 OID 25091)
-- Name: user_account user_account_login_unique; Type: CONSTRAINT; Schema: public; Owner: anakon
--

ALTER TABLE ONLY public.user_account
    ADD CONSTRAINT user_account_login_unique UNIQUE (login);


--
-- TOC entry 3267 (class 2606 OID 25093)
-- Name: user_account user_account_pkey; Type: CONSTRAINT; Schema: public; Owner: anakon
--

ALTER TABLE ONLY public.user_account
    ADD CONSTRAINT user_account_pkey PRIMARY KEY (id);


--
-- TOC entry 3269 (class 2606 OID 25095)
-- Name: user_query user_query_pkey; Type: CONSTRAINT; Schema: public; Owner: anakon
--

ALTER TABLE ONLY public.user_query
    ADD CONSTRAINT user_query_pkey PRIMARY KEY (id);


--
-- TOC entry 3271 (class 2606 OID 25096)
-- Name: dtd_kill_request dtd_kill_request_dtd_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: anakon
--

ALTER TABLE ONLY public.dtd_kill_request
    ADD CONSTRAINT dtd_kill_request_dtd_id_fkey FOREIGN KEY (dtd_id) REFERENCES public.dtd(id);


--
-- TOC entry 3272 (class 2606 OID 25101)
-- Name: dtd_kill_request dtd_kill_request_owner_login_fkey; Type: FK CONSTRAINT; Schema: public; Owner: anakon
--

ALTER TABLE ONLY public.dtd_kill_request
    ADD CONSTRAINT dtd_kill_request_owner_login_fkey FOREIGN KEY (owner_login) REFERENCES public.user_account(login);


--
-- TOC entry 3270 (class 2606 OID 25106)
-- Name: dtd dtd_owner_login_fkey; Type: FK CONSTRAINT; Schema: public; Owner: anakon
--

ALTER TABLE ONLY public.dtd
    ADD CONSTRAINT dtd_owner_login_fkey FOREIGN KEY (owner_login) REFERENCES public.user_account(login);


--
-- TOC entry 3273 (class 2606 OID 25111)
-- Name: user_query user_query_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: anakon
--

ALTER TABLE ONLY public.user_query
    ADD CONSTRAINT user_query_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.user_account(id);


-- Completed on 2026-06-19 18:43:45 CEST

--
-- PostgreSQL database dump complete
--

