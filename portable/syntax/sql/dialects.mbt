// GENERATED from CodeMirror 5's mode/sql/sql.js dialect table (via
// portable/modes/sql/mimes.mbt) by gen_dialects.py. Do not edit.
// Word lists are lower case and separated by white space.

///|
/// Standard SQL (`text/x-sql`).
pub let standard : Dialect = {
  name: "sql",
  keywords: (
    #|alter and as asc begin between by count create delete desc distinct drop
    #|from group having in insert into is join like limit not on or order
    #|select set table union update values where
  ),
  builtin: (
    #|bigint bit blob bool boolean char date datetime decimal double enum
    #|float float4 float8 int int1 int2 int3 int4 int8 integer long longblob
    #|longtext medium mediumblob mediumint mediumtext numeric precision real
    #|signed text time timestamp tinyblob tinyint tinytext unsigned varbinary
    #|varchar varcharacter year
  ),
  atoms: (
    #|false null true unknown
  ),
  client: "",
  dates: (
    #|date time timestamp
  ),
  operator_chars: "*+-%<>!=&|~^/",
  brackets: "{}()[]",
  punctuation: ";.,:",
  backslash_escapes: true,
  double_quote_strings: true,
  n_char_cast: false,
  charset_cast: false,
  binary_numbers: true,
  hex_numbers: true,
  decimalless_floats: false,
  zeroless_floats: false,
  slash_comments: false,
  hash_comments: false,
  dash_comment_space: false,
  escape_constants: false,
  variable_sigils: "",
  identifier_quotes: "",
  client_commands: false,
  bracket_identifiers: false,
}

///|
/// MySQL (`text/x-mysql`).
pub let mysql : Dialect = {
  name: "mysql",
  keywords: (
    #|accessible action add after algorithm all alter analyze and as asc
    #|asensitive at authors auto_increment autocommit avg avg_row_length
    #|before begin between binary binlog both btree by cache call cascade
    #|cascaded case catalog_name chain change changed character check
    #|checkpoint checksum class_origin client_statistics close coalesce code
    #|collate collation collations column columns comment commit committed
    #|completion concurrent condition connection consistent constraint
    #|contains continue contributors convert count create cross current
    #|current_date current_time current_timestamp current_user cursor data
    #|database databases day_hour day_microsecond day_minute day_second
    #|deallocate dec declare default delay_key_write delayed delete delimiter
    #|des_key_file desc describe deterministic dev_pop dev_samp deviance
    #|diagnostics directory disable discard distinct distinctrow div do drop
    #|dual dumpfile each else elseif enable enclosed end ends engine engines
    #|enum errors escape escaped even event events every execute exists exit
    #|explain extended fast fetch field fields first flush for force foreign
    #|found_rows from full fulltext function general get global grant grants
    #|group group_concat handler hash having help high_priority hosts
    #|hour_microsecond hour_minute hour_second if ignore ignore_server_ids
    #|import in index index_statistics infile inner innodb inout insensitive
    #|insert insert_method install interval into invoker is isolation iterate
    #|join key keys kill language last leading leave left level like limit
    #|linear lines list load local localtime localtimestamp lock logs loop
    #|low_priority master master_heartbeat_period
    #|master_ssl_verify_server_cert masters match max max_rows maxvalue
    #|message_text middleint migrate min min_rows minute_microsecond
    #|minute_second mod mode modifies modify mutex mysql_errno natural next no
    #|no_write_to_binlog not offline offset on one online open optimize option
    #|optionally or order out outer outfile pack_keys parser partition
    #|partitions password phase plugin plugins prepare preserve prev primary
    #|privileges procedure processlist profile profiles purge query quick
    #|range read read_write reads real rebuild recover references regexp
    #|relaylog release remove rename reorganize repair repeat repeatable
    #|replace require resignal restrict resume return returns revoke right
    #|rlike rollback rollup row row_format rtree savepoint schedule schema
    #|schema_name schemas second_microsecond security select sensitive
    #|separator serializable server session set share show signal slave slow
    #|smallint snapshot soname spatial specific sql sql_big_result
    #|sql_buffer_result sql_cache sql_calc_found_rows sql_no_cache
    #|sql_small_result sqlexception sqlstate sqlwarning ssl start starting
    #|starts status std stddev stddev_pop stddev_samp storage straight_join
    #|subclass_origin sum suspend table table_name table_statistics tables
    #|tablespace temporary terminated then to trailing transaction trigger
    #|triggers truncate uncommitted undo uninstall union unique unlock update
    #|upgrade usage use use_frm user user_resources user_statistics using
    #|utc_date utc_time utc_timestamp value values variables varying view
    #|views warnings when where while with work write xa xor year_month
    #|zerofill
  ),
  builtin: (
    #|bigint bit blob bool boolean char date datetime decimal double float
    #|float4 float8 int int1 int2 int3 int4 int8 integer long longblob
    #|longtext medium mediumblob mediumint mediumtext numeric precision signed
    #|text time timestamp tinyblob tinyint tinytext unsigned varbinary varchar
    #|varcharacter year
  ),
  atoms: (
    #|false null true unknown
  ),
  client: (
    #|charset clear connect edit ego exit go help nopager notee nowarning
    #|pager print prompt quit rehash source status system tee
  ),
  dates: (
    #|date time timestamp
  ),
  operator_chars: "*+-%<>!=&|^",
  brackets: "{}()[]",
  punctuation: ";.,:",
  backslash_escapes: true,
  double_quote_strings: true,
  n_char_cast: true,
  charset_cast: true,
  binary_numbers: true,
  hex_numbers: true,
  decimalless_floats: true,
  zeroless_floats: true,
  slash_comments: false,
  hash_comments: true,
  dash_comment_space: true,
  escape_constants: false,
  variable_sigils: "@",
  identifier_quotes: "`",
  client_commands: true,
  bracket_identifiers: false,
}

///|
/// MariaDB (`text/x-mariadb`).
pub let mariadb : Dialect = {
  name: "mariadb",
  keywords: (
    #|accessible action add after algorithm all alter always analyze and as
    #|asc asensitive at authors auto_increment autocommit avg avg_row_length
    #|before begin between binary binlog both btree by cache call cascade
    #|cascaded case catalog_name chain change changed character check
    #|checkpoint checksum class_origin client_statistics close coalesce code
    #|collate collation collations column columns comment commit committed
    #|completion concurrent condition connection consistent constraint
    #|contains continue contributors convert count create cross current
    #|current_date current_time current_timestamp current_user cursor data
    #|database databases day_hour day_microsecond day_minute day_second
    #|deallocate dec declare default delay_key_write delayed delete delimiter
    #|des_key_file desc describe deterministic dev_pop dev_samp deviance
    #|diagnostics directory disable discard distinct distinctrow div do drop
    #|dual dumpfile each else elseif enable enclosed end ends engine engines
    #|enum errors escape escaped even event events every execute exists exit
    #|explain extended fast fetch field fields first flush for force foreign
    #|found_rows from full fulltext function general generated get global
    #|grant grants group group_concat handler hard hash having help
    #|high_priority hosts hour_microsecond hour_minute hour_second if ignore
    #|ignore_server_ids import in index index_statistics infile inner innodb
    #|inout insensitive insert insert_method install interval into invoker is
    #|isolation iterate join key keys kill language last leading leave left
    #|level like limit linear lines list load local localtime localtimestamp
    #|lock logs loop low_priority master master_heartbeat_period
    #|master_ssl_verify_server_cert masters match max max_rows maxvalue
    #|message_text middleint migrate min min_rows minute_microsecond
    #|minute_second mod mode modifies modify mutex mysql_errno natural next no
    #|no_write_to_binlog not offline offset on one online open optimize option
    #|optionally or order out outer outfile pack_keys parser partition
    #|partitions password persistent phase plugin plugins prepare preserve
    #|prev primary privileges procedure processlist profile profiles purge
    #|query quick range read read_write reads real rebuild recover references
    #|regexp relaylog release remove rename reorganize repair repeat
    #|repeatable replace require resignal restrict resume return returns
    #|revoke right rlike rollback rollup row row_format rtree savepoint
    #|schedule schema schema_name schemas second_microsecond security select
    #|sensitive separator serializable server session set share show shutdown
    #|signal slave slow smallint snapshot soft soname spatial specific sql
    #|sql_big_result sql_buffer_result sql_cache sql_calc_found_rows
    #|sql_no_cache sql_small_result sqlexception sqlstate sqlwarning ssl start
    #|starting starts status std stddev stddev_pop stddev_samp storage
    #|straight_join subclass_origin sum suspend table table_name
    #|table_statistics tables tablespace temporary terminated then to trailing
    #|transaction trigger triggers truncate uncommitted undo uninstall union
    #|unique unlock update upgrade usage use use_frm user user_resources
    #|user_statistics using utc_date utc_time utc_timestamp value values
    #|variables varying view views virtual warnings when where while with work
    #|write xa xor year_month zerofill
  ),
  builtin: (
    #|bigint bit blob bool boolean char date datetime decimal double float
    #|float4 float8 int int1 int2 int3 int4 int8 integer long longblob
    #|longtext medium mediumblob mediumint mediumtext numeric precision signed
    #|text time timestamp tinyblob tinyint tinytext unsigned varbinary varchar
    #|varcharacter year
  ),
  atoms: (
    #|false null true unknown
  ),
  client: (
    #|charset clear connect edit ego exit go help nopager notee nowarning
    #|pager print prompt quit rehash source status system tee
  ),
  dates: (
    #|date time timestamp
  ),
  operator_chars: "*+-%<>!=&|^",
  brackets: "{}()[]",
  punctuation: ";.,:",
  backslash_escapes: true,
  double_quote_strings: true,
  n_char_cast: true,
  charset_cast: true,
  binary_numbers: true,
  hex_numbers: true,
  decimalless_floats: true,
  zeroless_floats: true,
  slash_comments: false,
  hash_comments: true,
  dash_comment_space: true,
  escape_constants: false,
  variable_sigils: "@",
  identifier_quotes: "`",
  client_commands: true,
  bracket_identifiers: false,
}

///|
/// SQLite (`text/x-sqlite`).
pub let sqlite : Dialect = {
  name: "sqlite",
  keywords: (
    #|abort action add after all alter analyze and as asc attach autoincrement
    #|before begin between by cascade case cast check collate column commit
    #|conflict constraint count create cross current_date current_time
    #|current_timestamp database default deferrable deferred delete desc
    #|detach distinct drop each else end escape except exclusive exists
    #|explain fail for foreign from full glob group having if ignore immediate
    #|in index indexed initially inner insert instead intersect into is isnull
    #|join key left like limit match natural no not notnull null of offset on
    #|or order outer plan pragma primary query raise recursive references
    #|regexp reindex release rename replace restrict right rollback row
    #|savepoint select set table temp temporary then to transaction trigger
    #|union unique update using vacuum values view virtual when where with
    #|without
  ),
  builtin: (
    #|bigint bit blob bool boolean char clob date datetime decimal double
    #|float int int2 int8 integer long longblob longtext medium mediumblob
    #|mediumint mediumtext numeric real signed text time timestamp tinyblob
    #|tinyint tinytext unsigned varchar year
  ),
  atoms: (
    #|current_date current_time current_timestamp null
  ),
  client: (
    #|auth backup bail binary changes check clone databases dbinfo dump echo
    #|eqp exit explain fullschema headers help import imposter indexes iotrace
    #|limit lint load log mode nullvalue once open output print prompt quit
    #|read restore save scanstats schema separator session shell show stats
    #|system tables testcase timeout timer trace vfsinfo vfslist vfsname width
  ),
  dates: (
    #|date datetime time timestamp
  ),
  operator_chars: "*+-%<>!=&|/~",
  brackets: "{}()[]",
  punctuation: ";.,:",
  backslash_escapes: true,
  double_quote_strings: false,
  n_char_cast: false,
  charset_cast: false,
  binary_numbers: false,
  hex_numbers: false,
  decimalless_floats: true,
  zeroless_floats: true,
  slash_comments: false,
  hash_comments: false,
  dash_comment_space: false,
  escape_constants: false,
  variable_sigils: "$:?@",
  identifier_quotes: "\"`",
  client_commands: false,
  bracket_identifiers: false,
}

///|
/// PostgreSQL (`text/x-pgsql`).
pub let postgres : Dialect = {
  name: "postgres",
  keywords: (
    #|a abort abs absent absolute access according action ada add admin after
    #|aggregate alias all allocate also alter always analyse analyze and any
    #|are array array_agg array_max_cardinality as asc asensitive assert
    #|assertion assignment asymmetric at atomic attach attribute attributes
    #|authorization avg backward base64 before begin begin_frame
    #|begin_partition bernoulli between bigint binary bit bit_length blob
    #|blocked bom boolean both breadth by c cache call called cardinality
    #|cascade cascaded case cast catalog catalog_name ceil ceiling chain char
    #|char_length character character_length character_set_catalog
    #|character_set_name character_set_schema characteristics characters check
    #|checkpoint class class_origin clob close cluster coalesce cobol collate
    #|collation collation_catalog collation_name collation_schema collect
    #|column column_name columns command_function command_function_code
    #|comment comments commit committed concurrently condition
    #|condition_number configuration conflict connect connection
    #|connection_name constant constraint constraint_catalog constraint_name
    #|constraint_schema constraints constructor contains content continue
    #|control conversion convert copy corr corresponding cost count covar_pop
    #|covar_samp create cross csv cube cume_dist current current_catalog
    #|current_date current_default_transform_group current_path current_role
    #|current_row current_schema current_time current_timestamp
    #|current_transform_group_for_type current_user cursor cursor_name cycle
    #|data database datalink datatype date datetime_interval_code
    #|datetime_interval_precision day db deallocate debug dec decimal declare
    #|default defaults deferrable deferred defined definer degree delete
    #|delimiter delimiters dense_rank depends depth deref derived desc
    #|describe descriptor detach detail deterministic diagnostics dictionary
    #|disable discard disconnect dispatch distinct dlnewcopy dlpreviouscopy
    #|dlurlcomplete dlurlcompleteonly dlurlcompletewrite dlurlpath
    #|dlurlpathonly dlurlpathwrite dlurlscheme dlurlserver dlvalue do document
    #|domain double drop dump dynamic dynamic_function dynamic_function_code
    #|each element else elseif elsif empty enable encoding encrypted end
    #|end_frame end_partition endexec enforced enum equals errcode error
    #|escape event every except exception exclude excluding exclusive exec
    #|execute exists exit exp explain expression extension external extract
    #|false family fetch file filter final first first_value flag float floor
    #|following for force foreach foreign fortran forward found frame_row free
    #|freeze from fs full function functions fusion g general generated get
    #|global go goto grant granted greatest group grouping groups handler
    #|having header hex hierarchy hint hold hour id identity if ignore ilike
    #|immediate immediately immutable implementation implicit import in
    #|include including increment indent index indexes indicator info inherit
    #|inherits initially inline inner inout input insensitive insert instance
    #|instantiable instead int integer integrity intersect intersection
    #|interval into invoker is isnull isolation join k key key_member key_type
    #|label lag language large last last_value lateral lead leading leakproof
    #|least left length level library like like_regex limit link listen ln
    #|load local localtime localtimestamp location locator lock locked log
    #|logged loop lower m map mapping match matched materialized max
    #|max_cardinality maxvalue member merge message message_length
    #|message_octet_length message_text method min minute minvalue mod mode
    #|modifies module month more move multiset mumps name names namespace
    #|national natural nchar nclob nesting new next nfc nfd nfkc nfkd nil no
    #|none normalize normalized not nothing notice notify notnull nowait
    #|nth_value ntile null nullable nullif nulls number numeric object
    #|occurrences_regex octet_length octets of off offset oids old on only
    #|open operator option options or order ordering ordinality others out
    #|outer output over overlaps overlay overriding owned owner p pad parallel
    #|parameter parameter_mode parameter_name parameter_ordinal_position
    #|parameter_specific_catalog parameter_specific_name
    #|parameter_specific_schema parser partial partition pascal passing
    #|passthrough password path percent percent_rank percentile_cont
    #|percentile_disc perform period permission pg_context pg_datatype_name
    #|pg_exception_context pg_exception_detail pg_exception_hint placing plans
    #|pli policy portion position position_regex power precedes preceding
    #|precision prepare prepared preserve primary print_strict_params prior
    #|privileges procedural procedure procedures program public publication
    #|query quote raise range rank read reads real reassign recheck recovery
    #|recursive ref references referencing refresh regr_avgx regr_avgy
    #|regr_count regr_intercept regr_r2 regr_slope regr_sxx regr_sxy regr_syy
    #|reindex relative release rename repeatable replace replica requiring
    #|reset respect restart restore restrict result result_oid return
    #|returned_cardinality returned_length returned_octet_length
    #|returned_sqlstate returning returns reverse revoke right role rollback
    #|rollup routine routine_catalog routine_name routine_schema routines row
    #|row_count row_number rows rowtype rule savepoint scale schema
    #|schema_name schemas scope scope_catalog scope_name scope_schema scroll
    #|search second section security select selective self sensitive sequence
    #|sequences serializable server server_name session session_user set setof
    #|sets share show similar simple size skip slice smallint snapshot some
    #|source space specific specific_name specifictype sql sqlcode sqlerror
    #|sqlexception sqlstate sqlwarning sqrt stable stacked standalone start
    #|state statement static statistics stddev_pop stddev_samp stdin stdout
    #|storage strict strip structure style subclass_origin submultiset
    #|subscription substring substring_regex succeeds sum symmetric sysid
    #|system system_time system_user t table table_name tables tablesample
    #|tablespace temp template temporary text then ties time timestamp
    #|timezone_hour timezone_minute to token top_level_count trailing
    #|transaction transaction_active transactions_committed
    #|transactions_rolled_back transform transforms translate translate_regex
    #|translation treat trigger trigger_catalog trigger_name trigger_schema
    #|trim trim_array true truncate trusted type types uescape unbounded
    #|uncommitted under unencrypted union unique unknown unlink unlisten
    #|unlogged unnamed unnest until untyped update upper uri usage use_column
    #|use_variable user user_defined_type_catalog user_defined_type_code
    #|user_defined_type_name user_defined_type_schema using vacuum valid
    #|validate validator value value_of values var_pop var_samp varbinary
    #|varchar variable_conflict variadic varying verbose version versioning
    #|view views volatile warning when whenever where while whitespace
    #|width_bucket window with within without work wrapper write xml xmlagg
    #|xmlattributes xmlbinary xmlcast xmlcomment xmlconcat xmldeclaration
    #|xmldocument xmlelement xmlexists xmlforest xmliterate xmlnamespaces
    #|xmlparse xmlpi xmlquery xmlroot xmlschema xmlserialize xmltable xmltext
    #|xmlvalidate year yes zone
  ),
  builtin: (
    #|bigint bigserial bit bool boolean box bytea char character cidr circle
    #|date decimal double float4 float8 inet int int2 int4 int8 integer
    #|interval json jsonb line lseg macaddr macaddr8 money numeric path pg_lsn
    #|point polygon precision real serial serial2 serial4 serial8 smallint
    #|smallserial text time timestamp timestamptz timetz tsquery tsvector
    #|txid_snapshot uuid varbit varchar varying xml zone
  ),
  atoms: (
    #|false null true unknown
  ),
  client: (
    #|source
  ),
  dates: (
    #|date time timestamp
  ),
  operator_chars: "*/+-%<>!=&|^/#@?~",
  brackets: "{}()[]",
  punctuation: ";.,:",
  backslash_escapes: false,
  double_quote_strings: false,
  n_char_cast: true,
  charset_cast: true,
  binary_numbers: true,
  hex_numbers: true,
  decimalless_floats: true,
  zeroless_floats: true,
  slash_comments: false,
  hash_comments: false,
  dash_comment_space: false,
  escape_constants: true,
  variable_sigils: "",
  identifier_quotes: "\"",
  client_commands: false,
  bracket_identifiers: false,
}

///|
/// Microsoft SQL Server (T-SQL) (`text/x-mssql`).
pub let mssql : Dialect = {
  name: "mssql",
  keywords: (
    #|add alter and as asc begin between by clustered collate constraint count
    #|create declare delete desc distinct drop exec for foreign from go group
    #|having holdlock if in index insert into is join key like limit nolock
    #|nonclustered not nowait on or order paglock primary proc readcommitted
    #|readcommittedlock readpast readuncommitted repeatableread rowlock select
    #|serializable set snapshot table tablock tablockx trigger union update
    #|updlock use values view where with
  ),
  builtin: (
    #| bigint binary bit char cursor decimal float hierarchyid image int money
    #|nchar ntext numeric nvarchar real smallint smallmoney sql_variant table
    #|text timestamp tinyint uniqueidentifier varbinary varchar xml
  ),
  atoms: (
    #|all and any between cross exists in inner is join left like not null or
    #|outer pivot right some unpivot
  ),
  client: (
    #|$partition binary_checksum checksum connectionproperty context_info
    #|current_request_id error_line error_message error_number error_procedure
    #|error_severity error_state formatmessage
    #|get_filestream_transaction_context getansinull host_id host_name isnull
    #|isnumeric min_active_rowversion newid newsequentialid object_id
    #|rowcount_big xact_state
  ),
  dates: (
    #|date datetime datetime2 datetimeoffset smalldatetime time
  ),
  operator_chars: "*+-%<>!=^&|/",
  brackets: "{}()",
  punctuation: ";.,:/",
  backslash_escapes: false,
  double_quote_strings: false,
  n_char_cast: false,
  charset_cast: false,
  binary_numbers: false,
  hex_numbers: false,
  decimalless_floats: false,
  zeroless_floats: false,
  slash_comments: false,
  hash_comments: false,
  dash_comment_space: false,
  escape_constants: false,
  variable_sigils: "@",
  identifier_quotes: "",
  client_commands: false,
  bracket_identifiers: true,
}

///|
/// Oracle PL/SQL (`text/x-plsql`).
pub let plsql : Dialect = {
  name: "plsql",
  keywords: (
    #|abort accept access add all alter and any array arraylen as asc assert
    #|assign at attributes audit authorization avg base_table begin between
    #|binary_integer body boolean by case cast char char_base check close
    #|cluster clusters colauth column comment commit compress connect
    #|connected constant constraint crash create current currval cursor
    #|data_base database date dba deallocate debugoff debugon decimal declare
    #|default definition delay delete desc digits dispose distinct do drop
    #|else elseif elsif enable end entry escape exception exception_init
    #|exchange exclusive exists exit external fast fetch file for force form
    #|from function generic goto grant group having identified if immediate in
    #|increment index indexes indicator initial initrans insert interface
    #|intersect into is key level library like limited local lock log logging
    #|long loop master maxextents maxtrans member minextents minus mislabel
    #|mode modify multiset new next no noaudit nocompress nologging noparallel
    #|not nowait number_base object of off offline on online only open option
    #|or order out package parallel partition pctfree pctincrease pctused
    #|pls_integer positive positiven pragma primary prior private privileges
    #|procedure public raise range raw read rebuild record ref references
    #|refresh release rename replace resource restrict return returning
    #|returns reverse revoke rollback row rowid rowlabel rownum rows run
    #|savepoint schema segment select separate session set share snapshot some
    #|space split sql start statement storage subtype successful synonym
    #|tabauth table tables tablespace task terminate then to trigger truncate
    #|type union unique unlimited unrecoverable unusable update use using
    #|validate value values variable view views when whenever where while with
    #|work
  ),
  builtin: (
    #|abs acos add_months ascii asin atan atan2 average bfile bfilename
    #|bigserial bit blob ceil character chartorowid chr clob concat convert
    #|cos cosh count dec decode deref dual dump dup_val_on_index empty error
    #|exp false float floor found glb greatest hextoraw initcap instr instrb
    #|int integer isopen last_day least length lengthb ln lower lpad ltrim lub
    #|make_ref max min mlslabel mod months_between natural naturaln nchar
    #|nclob new_time next_day nextval nls_charset_decl_len nls_charset_id
    #|nls_charset_name nls_initcap nls_lower nls_sort nls_upper nlssort
    #|no_data_found notfound null number numeric nvarchar2 nvl others power
    #|rawtohex real reftohex round rowcount rowidtochar rowtype rpad rtrim
    #|serial sign signtype sin sinh smallint soundex sqlcode sqlerrm sqrt
    #|stddev string substr substrb sum sysdate tan tanh text to_char to_date
    #|to_label to_multi_byte to_number to_single_byte translate true trunc uid
    #|unlogged upper user userenv varchar varchar2 variance varying vsize xml
  ),
  atoms: (
    #|false null true
  ),
  client: (
    #|appinfo arraysize autocommit autoprint autorecovery autotrace
    #|blockterminator break btitle cmdsep colsep compatibility compute concat
    #|copycommit copytypecheck define describe echo editfile embedded escape
    #|exec execute feedback flagger flush heading headsep instance linesize
    #|lno loboffset logsource long longchunksize markup native newpage
    #|numformat numwidth pagesize pause pno recsep recsepchar release
    #|repfooter repheader serveroutput shiftinout show showmode size spool
    #|sqlblanklines sqlcase sqlcode sqlcontinue sqlnumber sqlpluscompatibility
    #|sqlprefix sqlprompt sqlterminator suffix tab term termout time timing
    #|trimout trimspool ttitle underline verify version wrap
  ),
  dates: (
    #|date time timestamp
  ),
  operator_chars: "*/+-%<>!=~",
  brackets: "{}()[]",
  punctuation: ";.,:",
  backslash_escapes: true,
  double_quote_strings: true,
  n_char_cast: true,
  charset_cast: false,
  binary_numbers: true,
  hex_numbers: true,
  decimalless_floats: false,
  zeroless_floats: true,
  slash_comments: false,
  hash_comments: false,
  dash_comment_space: false,
  escape_constants: false,
  variable_sigils: "",
  identifier_quotes: "",
  client_commands: false,
  bracket_identifiers: false,
}

///|
/// Apache Hive (`text/x-hive`).
pub let hive : Dialect = {
  name: "hive",
  keywords: (
    #|$elem$ $key$ $value$ add admin after all alter analyze and archive as
    #|asc authorization before between binary both bucket buckets by cascade
    #|case cast change char cluster clustered clusterstatus collection column
    #|columns comment compact compactions compute concatenate conf continue
    #|create cross cube current current_date current_timestamp cursor data
    #|database databases day dbproperties decimal deferred defined delete
    #|delimited dependency desc describe directories directory disable
    #|distinct distribute drop elem_type else enable end escaped exchange
    #|exclusive exists explain export extended external fetch fields file
    #|fileformat first following for format formatted from full function
    #|functions grant group grouping having hold_ddltime hour idxproperties if
    #|ignore import in index indexes inner inpath inputdriver inputformat
    #|insert intersect interval into is items jar join keys lateral left less
    #|like limit lines load local location lock locks logical macro mapjoin
    #|materialized minus minute month more msck no_drop nocompress none noscan
    #|not of offline on option or order out outer outputdriver outputformat
    #|over overwrite owner partialscan partition partitioned partitions
    #|percent plus preceding preserve pretty principals procedure protection
    #|purge range rcfile read readonly reads rebuild recordreader recordwriter
    #|recover reduce regexp reload rename repair replace restrict revoke
    #|rewrite right rlike role roles rollup row rows schema schemas second
    #|select semi sequencefile serde serdeproperties server set sets shared
    #|show show_database skewed sort sorted ssl statistics stored streamtable
    #|table tables tablesample tblproperties temporary terminated textfile
    #|then tmp to touch transactions transform trigger truncate unarchive
    #|unbounded undo union uniquejoin unlock unset update uri use user using
    #|utc utc_tmestamp values view when where while window with year
  ),
  builtin: (
    #|array bigint bool boolean date datetime double float int key_type long
    #|map smallint string struct timestamp tinyint uniontype unsigned
    #|utctimestamp value_type varchar
  ),
  atoms: (
    #|false null true unknown
  ),
  client: "",
  dates: (
    #|date timestamp
  ),
  operator_chars: "*+-%<>!=",
  brackets: "{}()[]",
  punctuation: ";.,:",
  backslash_escapes: true,
  double_quote_strings: true,
  n_char_cast: false,
  charset_cast: false,
  binary_numbers: true,
  hex_numbers: true,
  decimalless_floats: false,
  zeroless_floats: false,
  slash_comments: false,
  hash_comments: false,
  dash_comment_space: false,
  escape_constants: false,
  variable_sigils: "",
  identifier_quotes: "",
  client_commands: false,
  bracket_identifiers: false,
}

///|
/// Cassandra CQL (`text/x-cassandra`).
pub let cassandra : Dialect = {
  name: "cassandra",
  keywords: (
    #|add all allow alter and any apply as asc authorize batch begin by
    #|clustering columnfamily compact consistency count create custom delete
    #|desc distinct drop each_quorum exists filtering from grant if in index
    #|insert into key keyspace keyspaces level limit local_one local_quorum
    #|modify nan norecursive nosuperuser not of on one order password
    #|permission permissions primary quorum rename revoke schema select set
    #|storage superuser table three to token truncate ttl two type unlogged
    #|update use user users using values where with writetime
  ),
  builtin: (
    #|ascii bigint blob boolean counter decimal double float frozen inet int
    #|list map static text timestamp timeuuid tuple uuid varchar varint
  ),
  atoms: (
    #|false infinity nan true
  ),
  client: "",
  dates: "",
  operator_chars: "<>=",
  brackets: "{}()[]",
  punctuation: ";.,:",
  backslash_escapes: true,
  double_quote_strings: false,
  n_char_cast: false,
  charset_cast: false,
  binary_numbers: false,
  hex_numbers: false,
  decimalless_floats: true,
  zeroless_floats: false,
  slash_comments: true,
  hash_comments: false,
  dash_comment_space: false,
  escape_constants: false,
  variable_sigils: "",
  identifier_quotes: "",
  client_commands: false,
  bracket_identifiers: false,
}

///|
/// Google Cloud Datastore GQL (`text/x-gql`).
pub let gql : Dialect = {
  name: "gql",
  keywords: (
    #|ancestor and asc by contains desc descendant distinct from group has in
    #|is limit offset on order select superset where
  ),
  builtin: (
    #|__key__ blob boolean datetime double first integer key null string
  ),
  atoms: (
    #|false true
  ),
  client: "",
  dates: (
    #|date time timestamp
  ),
  operator_chars: "*+-%<>!=",
  brackets: "{}()[]",
  punctuation: ";.,:",
  backslash_escapes: true,
  double_quote_strings: false,
  n_char_cast: false,
  charset_cast: false,
  binary_numbers: false,
  hex_numbers: false,
  decimalless_floats: false,
  zeroless_floats: false,
  slash_comments: false,
  hash_comments: false,
  dash_comment_space: false,
  escape_constants: false,
  variable_sigils: "",
  identifier_quotes: "",
  client_commands: false,
  bracket_identifiers: false,
}

///|
/// Greenplum (`text/x-gpsql`).
pub let greenplum : Dialect = {
  name: "greenplum",
  keywords: (
    #|abort absolute access action active add admin after aggregate all also
    #|alter always analyse analyze and any array as asc assertion assignment
    #|asymmetric at authorization backward before begin between bigint binary
    #|bit boolean both by cache called cascade cascaded case cast chain char
    #|character characteristics check checkpoint class close cluster coalesce
    #|codegen collate column comment commit committed concurrency concurrently
    #|configuration connection constraint constraints contains content
    #|continue conversion copy cost cpu_rate_limit create createdb
    #|createexttable createrole createuser cross csv cube current
    #|current_catalog current_date current_role current_schema current_time
    #|current_timestamp current_user cursor cycle data database day deallocate
    #|dec decimal declare decode default defaults deferrable deferred definer
    #|delete delimiter delimiters deny desc dictionary disable discard
    #|distinct distributed do document domain double drop dxl each else enable
    #|encoding encrypted end enum errors escape every except exchange exclude
    #|excluding exclusive execute exists explain extension external extract
    #|false family fetch fields filespace fill filter first float following
    #|for force foreign format forward freeze from full function global grant
    #|granted greatest group group_id grouping handler hash having header hold
    #|host hour identity if ignore ilike immediate immutable implicit in
    #|including inclusive increment index indexes inherit inherits initially
    #|inline inner inout input insensitive insert instead int integer
    #|intersect interval into invoker is isnull isolation join key language
    #|large last leading least left level like limit list listen load local
    #|localtime localtimestamp location lock log login mapping master match
    #|maxvalue median merge minute minvalue missing mode modifies modify month
    #|move name names national natural nchar new newline next no nocreatedb
    #|nocreateexttable nocreaterole nocreateuser noinherit nologin none
    #|noovercommit nosuperuser not nothing notify notnull nowait null nullif
    #|nulls numeric object of off offset oids old on only operator option
    #|options or order ordered others out outer over overcommit overlaps
    #|overlay owned owner parser partial partition partitions passing password
    #|percent percentile_cont percentile_disc placing plans position preceding
    #|precision prepare prepared preserve primary prior privileges procedural
    #|procedure protocol queue quote randomly range read readable reads real
    #|reassign recheck recursive ref references reindex reject relative
    #|release rename repeatable replace replica reset resource restart
    #|restrict returning returns revoke right role rollback rollup
    #|rootpartition row rows rule savepoint scatter schema scroll search
    #|second security segment select sequence serializable session
    #|session_user set setof sets share show similar simple smallint some
    #|split sql stable standalone start statement statistics stdin stdout
    #|storage strict strip subpartition subpartitions substring superuser
    #|symmetric sysid system table tablespace temp template temporary text
    #|then threshold ties time timestamp to trailing transaction treat trigger
    #|trim true truncate trusted type unbounded uncommitted unencrypted union
    #|unique unknown unlisten until update user using vacuum valid validation
    #|validator value values varchar variadic varying verbose version view
    #|volatile web when where whitespace window with within without work
    #|writable write xml xmlattributes xmlconcat xmlelement xmlexists
    #|xmlforest xmlparse xmlpi xmlroot xmlserialize year yes zone
  ),
  builtin: (
    #|bigint bigserial bit bool boolean box bytea char character cidr circle
    #|date decimal double float float4 float8 inet int int2 int4 int8 integer
    #|interval json jsonb line lseg macaddr macaddr8 money numeric path pg_lsn
    #|point polygon precision real serial serial2 serial4 serial8 smallint
    #|smallserial text time timestamp timestamptz timetz tsquery tsvector
    #|txid_snapshot uuid varbit varchar varying with without xml zone
  ),
  atoms: (
    #|false null true unknown
  ),
  client: (
    #|source
  ),
  dates: (
    #|date time timestamp
  ),
  operator_chars: "*+-%<>!=&|^/#@?~",
  brackets: "{}()[]",
  punctuation: ";.,:",
  backslash_escapes: true,
  double_quote_strings: false,
  n_char_cast: true,
  charset_cast: true,
  binary_numbers: true,
  hex_numbers: true,
  decimalless_floats: true,
  zeroless_floats: true,
  slash_comments: false,
  hash_comments: false,
  dash_comment_space: false,
  escape_constants: false,
  variable_sigils: "",
  identifier_quotes: "",
  client_commands: false,
  bracket_identifiers: false,
}

///|
/// Spark SQL (`text/x-sparksql`).
pub let sparksql : Dialect = {
  name: "sparksql",
  keywords: (
    #|add after all alter analyze and anti archive array as asc at between
    #|bucket buckets by cache cascade case cast change clear cluster clustered
    #|codegen collection column columns comment commit compact compactions
    #|compute concatenate cost create cross cube current current_date
    #|current_timestamp data database databases dbproperties defined delete
    #|delimited deny desc describe dfs directories distinct distribute drop
    #|else end escaped except exchange exists explain export extended external
    #|false fields fileformat first following for format formatted from full
    #|function functions global grant group grouping having if ignore import
    #|in index indexes inner inpath inputformat insert intersect interval into
    #|is items join keys last lateral lazy left like limit lines list load
    #|local location lock locks logical macro map minus msck natural no not
    #|null nulls of on optimize option options or order out outer outputformat
    #|over overwrite partition partitioned partitions percent preceding
    #|principals purge range recordreader recordwriter recover reduce refresh
    #|regexp rename repair replace reset restrict revoke right rlike role
    #|roles rollback rollup row rows schema schemas select semi separated
    #|serde serdeproperties set sets show skewed sort sorted start statistics
    #|stored stratify struct table tables tablesample tblproperties temp
    #|temporary terminated then to touch transaction transactions transform
    #|true truncate unarchive unbounded uncache union unlock unset use using
    #|values view when where window with
  ),
  builtin: (
    #|abs acos acosh add_months aggregate and any approx_count_distinct
    #|approx_percentile array array_contains array_distinct array_except
    #|array_intersect array_join array_max array_min array_position
    #|array_remove array_repeat array_sort array_union arrays_overlap
    #|arrays_zip ascii asin asinh assert_true atan atan2 atanh avg base64
    #|between bigint bin binary bit_and bit_count bit_get bit_length bit_or
    #|bit_xor bool_and bool_or boolean bround btrim cardinality case cast cbrt
    #|ceil ceiling char char_length character_length chr coalesce collect_list
    #|collect_set concat concat_ws conv corr cos cosh cot count count_if
    #|count_min_sketch covar_pop covar_samp crc32 cume_dist current_catalog
    #|current_database current_date current_timestamp current_timezone
    #|current_user date date_add date_format date_from_unix_date date_part
    #|date_sub date_trunc datediff day dayofmonth dayofweek dayofyear decimal
    #|decode degrees delimited dense_rank div double e element_at elt encode
    #|every exists exp explode explode_outer expm1 extract factorial filter
    #|find_in_set first first_value flatten float floor forall format_number
    #|format_string from_csv from_json from_unixtime from_utc_timestamp
    #|get_json_object getbit greatest grouping grouping_id hash hex hour hypot
    #|if ifnull in initcap inline inline_outer input_file_block_length
    #|input_file_block_start input_file_name inputformat instr int isnan
    #|isnotnull isnull java_method json_array_length json_object_keys
    #|json_tuple kurtosis lag last last_day last_value lcase lead least left
    #|length levenshtein like ln locate log log10 log1p log2 lower lpad ltrim
    #|make_date make_dt_interval make_interval make_timestamp make_ym_interval
    #|map map_concat map_entries map_filter map_from_arrays map_from_entries
    #|map_keys map_values map_zip_with max max_by md5 mean min min_by minute
    #|mod monotonically_increasing_id month months_between named_struct nanvl
    #|negative next_day not now nth_value ntile nullif nvl nvl2 octet_length
    #|or outputformat overlay parse_url percent_rank percentile
    #|percentile_approx pi pmod posexplode posexplode_outer position positive
    #|pow power printf quarter radians raise_error rand randn random rank
    #|rcfile reflect regexp regexp_extract regexp_extract_all regexp_like
    #|regexp_replace repeat replace reverse right rint rlike round row_number
    #|rpad rtrim schema_of_csv schema_of_json second sentences sequence
    #|sequencefile serde session_window sha sha1 sha2 shiftleft shiftright
    #|shiftrightunsigned shuffle sign signum sin sinh size skewness slice
    #|smallint some sort_array soundex space spark_partition_id split sqrt
    #|stack std stddev stddev_pop stddev_samp str_to_map string struct substr
    #|substring substring_index sum tan tanh textfile timestamp
    #|timestamp_micros timestamp_millis timestamp_seconds tinyint to_csv
    #|to_date to_json to_timestamp to_unix_timestamp to_utc_timestamp
    #|transform transform_keys transform_values translate trim trunc try_add
    #|try_divide typeof ucase unbase64 unhex uniontype unix_date unix_micros
    #|unix_millis unix_seconds unix_timestamp upper uuid var_pop var_samp
    #|variance version weekday weekofyear when width_bucket window xpath
    #|xpath_boolean xpath_double xpath_float xpath_int xpath_long xpath_number
    #|xpath_short xpath_string xxhash64 year zip_with
  ),
  atoms: (
    #|false null true
  ),
  client: "",
  dates: (
    #|date time timestamp
  ),
  operator_chars: "*/+-%<>!=~&|^",
  brackets: "{}()[]",
  punctuation: ";.,:",
  backslash_escapes: true,
  double_quote_strings: true,
  n_char_cast: false,
  charset_cast: false,
  binary_numbers: false,
  hex_numbers: false,
  decimalless_floats: false,
  zeroless_floats: true,
  slash_comments: false,
  hash_comments: false,
  dash_comment_space: false,
  escape_constants: false,
  variable_sigils: "",
  identifier_quotes: "",
  client_commands: false,
  bracket_identifiers: false,
}

///|
/// Esper EPL (`text/x-esper`).
pub let esper : Dialect = {
  name: "esper",
  keywords: (
    #|after all alter and as asc at avedev avg between by case cast coalesce
    #|count create current_timestamp day days define delete desc distinct drop
    #|else end escape events every exists false first from full group having
    #|hour hours in inner insert instanceof into irstream is istream join last
    #|lastweekday left like limit match_recognize matches max measures median
    #|metadatasql millisecond milliseconds min minute minutes msec not null
    #|offset on or order outer output partition pattern prev prior regexp
    #|retain-intersection retain-union right rstream sec second seconds select
    #|set snapshot some sql stddev sum table then true unidirectional union
    #|until update values variable weekday when where window
  ),
  builtin: "",
  atoms: (
    #|false null true
  ),
  client: (
    #|source
  ),
  dates: (
    #|time
  ),
  operator_chars: "*+-%<>!=&|^/#@?~",
  brackets: "{}()[]",
  punctuation: ";.,:",
  backslash_escapes: true,
  double_quote_strings: false,
  n_char_cast: false,
  charset_cast: false,
  binary_numbers: true,
  hex_numbers: true,
  decimalless_floats: true,
  zeroless_floats: true,
  slash_comments: false,
  hash_comments: false,
  dash_comment_space: false,
  escape_constants: false,
  variable_sigils: "",
  identifier_quotes: "",
  client_commands: false,
  bracket_identifiers: false,
}

///|
/// Trino (`text/x-trino`).
pub let trino : Dialect = {
  name: "trino",
  keywords: (
    #|abs absent acos add admin after all all_match alter analyze and any
    #|any_match approx_distinct approx_most_frequent approx_percentile
    #|approx_set arbitrary array_agg array_distinct array_except
    #|array_intersect array_join array_max array_min array_position
    #|array_remove array_sort array_union arrays_overlap as asc asin at
    #|at_timezone atan atan2 authorization avg bar bernoulli beta_cdf between
    #|bing_tile bing_tile_at bing_tile_coordinates bing_tile_polygon
    #|bing_tile_quadkey bing_tile_zoom_level bing_tiles_around bit_count
    #|bitwise_and bitwise_and_agg bitwise_left_shift bitwise_not bitwise_or
    #|bitwise_or_agg bitwise_right_shift bitwise_right_shift_arithmetic
    #|bitwise_xor bool_and bool_or both by call cardinality cascade case cast
    #|catalogs cbrt ceil ceiling char2hexint checksum chr classify coalesce
    #|codepoint column columns combinations comment commit committed concat
    #|concat_ws conditional constraint contains contains_sequence
    #|convex_hull_agg copartition corr cos cosh cosine_similarity count
    #|count_if covar_pop covar_samp crc32 create cross cube cume_dist current
    #|current_catalog current_date current_groups current_path current_role
    #|current_schema current_time current_timestamp current_timezone
    #|current_user data date_add date_diff date_format date_parse date_trunc
    #|day day_of_month day_of_week day_of_year deallocate default define
    #|definer degrees delete dense_rank deny desc describe descriptor distinct
    #|distributed dow doy drop e element_at else empty empty_approx_set
    #|encoding end error escape evaluate_classifier_predictions every except
    #|excluding execute exists exp explain extract false features fetch filter
    #|final first first_value flatten floor following for format
    #|format_datetime format_number from from_base from_base32 from_base64
    #|from_base64url from_big_endian_32 from_big_endian_64
    #|from_encoded_polyline from_geojson_geometry from_hex from_ieee754_32
    #|from_ieee754_64 from_iso8601_date from_iso8601_timestamp
    #|from_iso8601_timestamp_nanos from_unixtime from_unixtime_nanos from_utf8
    #|full functions geometric_mean geometry_from_hadoop_shape
    #|geometry_invalid_reason geometry_nearest_points geometry_to_bing_tiles
    #|geometry_union geometry_union_agg grant granted grants graphviz
    #|great_circle_distance greatest group grouping groups hamming_distance
    #|hash_counts having histogram hmac_md5 hmac_sha1 hmac_sha256 hmac_sha512
    #|hour human_readable_seconds if ignore in including index infinity
    #|initial inner input insert intersect intersection_cardinality into
    #|inverse_beta_cdf inverse_normal_cdf invoker io is is_finite is_infinite
    #|is_json_scalar is_nan isolation jaccard_index join json_array
    #|json_array_contains json_array_get json_array_length json_exists
    #|json_extract json_extract_scalar json_format json_object json_parse
    #|json_query json_size json_value keep key keys kurtosis lag last
    #|last_day_of_month last_value lateral lead leading learn_classifier
    #|learn_libsvm_classifier learn_libsvm_regressor learn_regressor least
    #|left length level levenshtein_distance like limit line_interpolate_point
    #|line_interpolate_points line_locate_point listagg ln local localtime
    #|localtimestamp log log10 log2 logical lower lpad ltrim luhn_check
    #|make_set_digest map_agg map_concat map_entries map_filter
    #|map_from_entries map_keys map_union map_values map_zip_with match
    #|match_recognize matched matches materialized max max_by md5 measures
    #|merge merge_set_digest millisecond min min_by minute mod month
    #|multimap_agg multimap_from_entries murmur3 nan natural next nfc nfd nfkc
    #|nfkd ngrams no none none_match normal_cdf normalize not now nth_value
    #|ntile null nullif nulls numeric_histogram object objectid_timestamp of
    #|offset omit on one only option or order ordinality outer output over
    #|overflow parse_data_size parse_datetime parse_duration partition
    #|partitions passing past path pattern per percent_rank permute pi
    #|position pow power preceding prepare privileges properties prune
    #|qdigest_agg quarter quotes radians rand random range rank read recursive
    #|reduce reduce_agg refresh regexp_count regexp_extract regexp_extract_all
    #|regexp_like regexp_position regexp_replace regexp_split regr_intercept
    #|regr_slope regress rename render repeat repeatable replace reset respect
    #|restrict returning reverse revoke rgb right role roles rollback rollup
    #|round row_number rows rpad rtrim running scalar schema schemas second
    #|security seek select sequence serializable session set sets sha1 sha256
    #|sha512 show shuffle sign simplify_geometry sin skewness skip slice some
    #|soundex spatial_partitioning spatial_partitions split split_part
    #|split_to_map split_to_multimap spooky_hash_v2_32 spooky_hash_v2_64 sqrt
    #|st_area st_asbinary st_astext st_boundary st_buffer st_centroid
    #|st_contains st_convexhull st_coorddim st_crosses st_difference
    #|st_dimension st_disjoint st_distance st_endpoint st_envelope
    #|st_envelopeaspts st_equals st_exteriorring st_geometries
    #|st_geometryfromtext st_geometryn st_geometrytype st_geomfrombinary
    #|st_interiorringn st_interiorrings st_intersection st_intersects
    #|st_isclosed st_isempty st_isring st_issimple st_isvalid st_length
    #|st_linefromtext st_linestring st_multipoint st_numgeometries
    #|st_numinteriorring st_numpoints st_overlaps st_point st_pointn st_points
    #|st_polygon st_relate st_startpoint st_symdifference st_touches st_union
    #|st_within st_x st_xmax st_xmin st_y st_ymax st_ymin start starts_with
    #|stats stddev stddev_pop stddev_samp string strpos subset substr
    #|substring sum system table tables tablesample tan tanh tdigest_agg text
    #|then ties timestamp_objectid timezone_hour timezone_minute to to_base
    #|to_base32 to_base64 to_base64url to_big_endian_32 to_big_endian_64
    #|to_char to_date to_encoded_polyline to_geojson_geometry to_geometry
    #|to_hex to_ieee754_32 to_ieee754_64 to_iso8601 to_milliseconds
    #|to_spherical_geography to_timestamp to_unixtime to_utf8 trailing
    #|transaction transform transform_keys transform_values translate trim
    #|trim_array true truncate try try_cast type typeof uescape unbounded
    #|uncommitted unconditional union unique unknown unmatched unnest update
    #|upper url_decode url_encode url_extract_fragment url_extract_host
    #|url_extract_parameter url_extract_path url_extract_port
    #|url_extract_protocol url_extract_query use user using utf16 utf32 utf8
    #|validate value value_at_quantile values values_at_quantiles var_pop
    #|var_samp variance verbose version view week week_of_year when where
    #|width_bucket wilson_interval_lower wilson_interval_upper window with
    #|with_timezone within without word_stem work wrapper write xxhash64 year
    #|year_of_week yow zip zip_with
  ),
  builtin: (
    #|array bigint bingtile boolean char codepoints color date decimal double
    #|function geometry hyperloglog int integer interval ipaddress joniregexp
    #|json json2016 jsonpath kdbtree likepattern map model objectid
    #|p4hyperloglog precision qdigest re2jregexp real regressor row setdigest
    #|smallint sphericalgeography tdigest time timestamp tinyint uuid
    #|varbinary varchar zone
  ),
  atoms: (
    #|false null true unknown
  ),
  client: "",
  dates: (
    #|date time timestamp zone
  ),
  operator_chars: "[]|<>=!-+*/%",
  brackets: "{}()[]",
  punctuation: ";.,:",
  backslash_escapes: true,
  double_quote_strings: false,
  n_char_cast: false,
  charset_cast: false,
  binary_numbers: false,
  hex_numbers: true,
  decimalless_floats: true,
  zeroless_floats: true,
  slash_comments: false,
  hash_comments: false,
  dash_comment_space: false,
  escape_constants: false,
  variable_sigils: "",
  identifier_quotes: "",
  client_commands: false,
  bracket_identifiers: false,
}
