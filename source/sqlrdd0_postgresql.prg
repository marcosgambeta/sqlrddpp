// SQLRDD Startup
// Copyright (c) 2003 - Marcelo Lombardo  <lombardo@uol.com.br>

// $BEGIN_LICENSE$
// This program is free software; you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation; either version 2, or (at your option)
// any later version.
//
// This program is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with this software; see the file COPYING.  If not, write to
// the Free Software Foundation, Inc., 59 Temple Place, Suite 330,
// Boston, MA 02111-1307 USA (or visit the web site http://www.gnu.org/).
//
// As a special exception, the xHarbour Project gives permission for
// additional uses of the text contained in its release of xHarbour.
//
// The exception is that, if you link the xHarbour libraries with other
// files to produce an executable, this does not by itself cause the
// resulting executable to be covered by the GNU General Public License.
// Your use of that executable is in no way restricted on account of
// linking the xHarbour library code into it.
//
// This exception does not however invalidate any other reasons why
// the executable file might be covered by the GNU General Public License.
//
// This exception applies only to the code released by the xHarbour
// Project under the name xHarbour.  If you copy code from other
// xHarbour Project or Free Software Foundation releases into a copy of
// xHarbour, as the General Public License permits, the exception does
// not apply to the code that you add in this way.  To avoid misleading
// anyone as to the status of such modified files, you must delete
// this exception notice from them.
//
// If you write modifications of your own for xHarbour, it is your choice
// whether to permit this exception to apply to your modifications.
// If you do not wish that, delete this exception notice.
// $END_LICENSE$

// xHarbour compatibility
#ifdef __XHARBOUR__
#xtranslate HB_HASH([<x,...>]) => hash(<x>)
#xtranslate HB_HALLOCATE([<x,...>]) => hallocate(<x>)
#xtranslate HB_HPOS([<x,...>]) => hgetpos(<x>)
#xtranslate HB_HVALUEAT([<x,...>]) => hgetvalueat(<x>)
#xtranslate HB_HVALUEAT([<x,...>]) => hsetvalueat(<x>)
#xtranslate HB_HDELAT([<x,...>]) => hdelat(<x>)
#xtranslate HB_HEVAL([<x,...>]) => heval(<x>)
#endif

#include <common.ch>
#include <error.ch>
#include <rddsys.ch>
#include <hbclass.ch>

#include "sqlrddpp.ch"
#include "sqlrdd.ch"
#include "sqlodbc.ch"
#include "msg.ch"

#define HB_FALSE 0
#define HB_TRUE 1
//REQUEST XHB_LIB
REQUEST HB_Deserialize
REQUEST HB_Serialize

// Need this modules linked
REQUEST SR_WORKAREA

#ifndef __XHARBOUR__
Static s_mutex := hb_mutexcreate()
#endif
Static s_aConnections := {}
Static s_nActiveConnection := 0

Static s_lTblMgmnt := .F.
Static s_EvalFilters := .F.
Static s_RecnoName := "SR_RECNO"
Static s_DeletedName := "SR_DELETED"
Static s_cCollation := ""
Static s_cToolsOwner := ""
Static s_cIntenalID := NIL
Static s_lFastOpenWA := .T.
Static s_nMaxRowCache := 1000
Static s_nFetchSize := 10
Static s_lSyntheticInd := .F.
Static s_cSynthetiVInd := ""
Static s_lCheckMgmntInd := .T.
Static s_cRDDTemp := "DBFCDX"

Static s_cTblSpaceData := ""
Static s_cTblSpaceIndx := ""
Static s_cTblSpaceLob := ""

Static s_hMultilangColumns
Static s_nSyntheticIndexMinimun := 3

Static s_lErrorOnGotoToInvalidRecord := .F.

Static s_lUseNullsFirst := .T.

Static s_lExpressionIndex := .T.

Static s_lRowCompare := .T.

Static s_lIndexNotNull := .T.

//----------------------------------------------------------------------------//

Procedure SR_Init()
Return

//----------------------------------------------------------------------------//

FUNCTION SR_GetCnn(nConnection)

   DEFAULT nConnection TO s_nActiveConnection

   IF SR_CheckCnn(nConnection)
      Return s_aConnections[nConnection]
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

FUNCTION SR_CheckCnn(nConnection)

   DEFAULT nConnection TO s_nActiveConnection

   IF nConnection > Len(s_aConnections) .OR. nConnection == 0
      Return .F.
   ENDIF

Return .T.

//----------------------------------------------------------------------------//

FUNCTION SR_GetConnection(nConnection)

   DEFAULT nConnection TO s_nActiveConnection

   SR_CheckConnection(nConnection)

Return s_aConnections[nConnection]

//----------------------------------------------------------------------------//

FUNCTION SR_CheckConnection(nConnection)

   DEFAULT nConnection TO s_nActiveConnection

   IF nConnection > Len(s_aConnections) .OR. nConnection == 0 .OR. nConnection < 0
      Return SR_RuntimeErr("SR_CheckConnection()", SR_Msg(7))
   ENDIF

Return s_aConnections[nConnection]

//----------------------------------------------------------------------------//

FUNCTION SR_SetNextQuery(cSql)

   Local cOld

   SR_CheckConnection(s_nActiveConnection)
   cOld := s_aConnections[s_nActiveConnection]:cNextQuery

   IF cSql != NIL
      s_aConnections[s_nActiveConnection]:cNextQuery := cSql
   ENDIF

Return cOld

//----------------------------------------------------------------------------//

FUNCTION SR_GetSyntheticIndexMinimun()

   Local nRet := s_nSyntheticIndexMinimun

Return nRet

//----------------------------------------------------------------------------//

FUNCTION SR_SetSyntheticIndexMinimun(nSet)

   Local nOld := s_nSyntheticIndexMinimun

   IF HB_IsNumeric(nSet)
      s_nSyntheticIndexMinimun := Min(nSet, 10)
   ENDIF

Return nOld

//----------------------------------------------------------------------------//

// Enables/disables the use of native PostgreSQL expression indexes for
// index keys built with translatable Harbour functions (UPPER, SUBSTR,
// LEFT, STRZERO, ...). When disabled, such keys fall back to the classic
// synthetic INDKEY_ column.

FUNCTION SR_SetExpressionIndex(lSet)

   Local lOld := s_lExpressionIndex

   IF HB_IsLogical(lSet)
      s_lExpressionIndex := lSet
   ENDIF

Return lOld

//----------------------------------------------------------------------------//

FUNCTION SR_GetExpressionIndex()

Return s_lExpressionIndex

//----------------------------------------------------------------------------//

// Enables/disables expressing index navigation as a row constructor
// comparison - (a, b, c) >= (x, y, z) - instead of the equivalent set of
// alternatives ORed together and sent as UNIONed subselects. The row form
// maps onto a multi column btree and is dramatically faster; disable it to
// go back to the previous SQL if a plan ever regresses.

FUNCTION SR_SetRowCompare(lSet)

   Local lOld := s_lRowCompare

   IF HB_IsLogical(lSet)
      s_lRowCompare := lSet
   ENDIF

Return lOld

//----------------------------------------------------------------------------//

FUNCTION SR_GetRowCompare()

Return s_lRowCompare

//----------------------------------------------------------------------------//

// Enables/disables normalizing key columns at index creation: existing NULLs
// become ''/0 and the column becomes NOT NULL DEFAULT ''/0, restoring the
// xBase semantics (DBF has no NULL). Without it, rows holding NULL in a key
// column are unreachable by column based navigation - the synthetic index
// masked this by rendering NULL as spaces inside the client built key.

FUNCTION SR_SetIndexNotNull(lSet)

   Local lOld := s_lIndexNotNull

   IF HB_IsLogical(lSet)
      s_lIndexNotNull := lSet
   ENDIF

Return lOld

//----------------------------------------------------------------------------//

FUNCTION SR_GetIndexNotNull()

Return s_lIndexNotNull

//----------------------------------------------------------------------------//

FUNCTION SR_CheckMgmntInd(nSet)

   Local nOld := s_lCheckMgmntInd

   IF HB_IsLogical(nSet)
      s_lCheckMgmntInd := nSet
   ENDIF

Return nOld

//----------------------------------------------------------------------------//

FUNCTION SR_SetSyntheticIndex(lSet)

   Local lOld := s_lSyntheticInd

   IF HB_IsLogical(lSet)
      s_lSyntheticInd := lSet
   ENDIF

Return lOld

//----------------------------------------------------------------------------//

FUNCTION SR_GetSyntheticIndex()

Return s_lSyntheticInd

//----------------------------------------------------------------------------//

FUNCTION SR_SetSVIndex(cSet)

   Local cOld := s_cSynthetiVInd

   IF HB_IsChar(cSet)
      IF Len(cSet) != 3 .OR. " " $ cSet .OR. "." $ cSet
         SR_RuntimeErr("SR_SetSVIndex()", "Invalid parameter: " + cSet)
      ENDIF
      s_cSynthetiVInd := cSet
   ENDIF

Return cOld

//----------------------------------------------------------------------------//

FUNCTION SR_GetSVIndex()

   Local cRet := s_cSynthetiVInd

   s_cSynthetiVInd := ""

Return cRet

//----------------------------------------------------------------------------//

FUNCTION SR_SetFastOpen(lSet)

   Local lOld := s_lFastOpenWA

   IF HB_IsLogical(lSet)
      s_lFastOpenWA := lSet
   ENDIF

Return lOld

//----------------------------------------------------------------------------//

FUNCTION SR_SetExclusiveManagement(lSet)

   Local lOld := !s_lFastOpenWA

   IF HB_IsLogical(lSet)
      s_lFastOpenWA := !lSet
   ENDIF

Return lOld

//----------------------------------------------------------------------------//

FUNCTION SR_SetTblSpaceData(cSet)

   Local cOld := s_cTblSpaceData
   Local oSql

   IF HB_IsChar(cSet)
      s_cTblSpaceData := cSet
   ELSEIF Empty(s_cTblSpaceData)
      oSql := SR_GetConnection()
      IF !Empty(oSql:cDsnTblData)
         Return oSql:cDsnTblData
      ENDIF
   ENDIF

Return cOld

//----------------------------------------------------------------------------//

FUNCTION SR_SetTblSpaceIndx(cSet)

   Local cOld := s_cTblSpaceIndx
   Local oSql

   IF HB_IsChar(cSet)
      s_cTblSpaceIndx := cSet
   ELSEIF Empty(s_cTblSpaceIndx)
      oSql := SR_GetConnection()
      If !Empty(oSql:cDsnTblIndx)
         Return oSql:cDsnTblIndx
      ENDIF
   ENDIF

Return cOld

//----------------------------------------------------------------------------//

FUNCTION SR_SetTblSpaceLob(cSet)

   Local cOld := s_cTblSpaceLob
   Local oSql

   IF HB_IsChar(cSet)
      s_cTblSpaceLob := cSet
   ELSEIF Empty(s_cTblSpaceLob)
      oSql := SR_GetConnection()
      IF !Empty(oSql:cDsnTblLob)
         Return oSql:cDsnTblLob
      ENDIF
   ENDIF

Return cOld

//----------------------------------------------------------------------------//

FUNCTION SR_SetRDDTemp(cSet)

   Local cOld := s_cRDDTemp

   IF HB_IsChar(cSet)
      s_cRDDTemp := cSet
   ENDIF

Return cOld

//----------------------------------------------------------------------------//

FUNCTION SR_GetFastOpen()

Return s_lFastOpenWA

//----------------------------------------------------------------------------//

FUNCTION SR_GetActiveConnection()

Return s_nActiveConnection

//----------------------------------------------------------------------------//

FUNCTION SR_SetActiveConnection(nCnn)

   Local nOld

   nOld := s_nActiveConnection
   DEFAULT nCnn TO 1

   IF nCnn != 0 .AND. nCnn <= Len(s_aConnections)
      s_nActiveConnection := nCnn
   ELSE
      Return -1
   ENDIF

Return nOld

//----------------------------------------------------------------------------//

FUNCTION SR_AddConnection(nType, cDSN, cUser, cPassword, cOwner, lCounter, lAutoCommit, lNoSetEnv, nTimeout)

   Local nRet := -1
   Local oConnect
   Local oConnect2

#ifndef __XHARBOUR__
   hb_mutexlock(s_mutex)
#endif

   DEFAULT nType TO CONNECT_ODBC
   DEFAULT lAutoCommit TO .F.
   DEFAULT lCounter TO .F.
   DEFAULT cOwner TO ""
   DEFAULT lNoSetEnv TO .F.

   // The macro execution is used to NOT link the connection class if we don't need it
   // The programmer MUST declare the needed connection class using REQUEST in PRG source

   Switch nType
   Case CONNECT_ODBC
   Case CONNECT_ODBC_NOEXLOCK
#ifndef MYSQLRDD
      oConnect := &("SR_ODBC()")
      oConnect2 := &("SR_ODBC()")
#endif
      Exit
   Case CONNECT_MYSQL
   Case CONNECT_MYSQL_NOEXLOCK
      oConnect := &("SR_MYSQL()")
      oConnect2 := &("SR_MYSQL()")
      Exit
   Case CONNECT_POSTGRES
   Case CONNECT_POSTGRES_NOEXLOCK
#ifndef MYSQLRDD
      oConnect := &("SR_PGS()")
      oConnect2 := &("SR_PGS()")
#endif
      Exit
   Case CONNECT_ORACLE
   Case CONNECT_ORACLE_NOEXLOCK
#ifndef MYSQLRDD
      oConnect := &("SR_ORACLE()")
      oConnect2 := &("SR_ORACLE()")
#endif
      Exit
   Case CONNECT_ORACLE2
   Case CONNECT_ORACLE2_NOEXLOCK
#ifndef MYSQLRDD
      oConnect := &("SR_ORACLE2()")
      oConnect2 := &("SR_ORACLE2()")
#endif
      Exit
   Case CONNECT_FIREBIRD
   Case CONNECT_FIREBIRD_NOEXLOCK
#ifndef MYSQLRDD
      oConnect := &("SR_FIREBIRD()")
      oConnect2 := &("SR_FIREBIRD()")
#endif
      Exit
   Case CONNECT_FIREBIRD3
   Case CONNECT_FIREBIRD3_NOEXLOCK
#ifndef MYSQLRDD
      oConnect := &("SR_FIREBIRD3()")
      oConnect2 := &("SR_FIREBIRD3()")
#endif
      Exit
   Case CONNECT_FIREBIRD4
   Case CONNECT_FIREBIRD4_NOEXLOCK
#ifndef MYSQLRDD
      oConnect := &("SR_FIREBIRD4()")
      oConnect2 := &("SR_FIREBIRD4()")
#endif
      Exit
   Case CONNECT_FIREBIRD5
   Case CONNECT_FIREBIRD5_NOEXLOCK
#ifndef MYSQLRDD
      oConnect := &("SR_FIREBIRD5()")
      oConnect2 := &("SR_FIREBIRD5()")
#endif
      Exit
   //CASE CONNECT_MARIA (deprecated)
   Case CONNECT_MARIADB
   //CASE CONNECT_MARIA_NOEXLOCK (deprecated)
   Case CONNECT_MARIADB_NOEXLOCK
#ifndef MYSQLRDD
      //oConnect := &("SR_MARIA()") (deprecated)
      oConnect := &("SR_MARIADB()")
      //oConnect2 := &("SR_MARIA()") (deprecated)
      oConnect2 := &("SR_MARIADB()")
#endif
      Exit
   Case CONNECT_ODBC_QUERY_ONLY
#ifndef MYSQLRDD
      oConnect := &("SR_ODBC()")
      oConnect:lQueryOnly := .T.
#endif
      Exit
   Case CONNECT_ORACLE_QUERY_ONLY
#ifndef MYSQLRDD
      oConnect := &("SR_ORACLE()")
      oConnect:lQueryOnly := .T.
#endif
      Exit
   Case CONNECT_ORACLE2_QUERY_ONLY
#ifndef MYSQLRDD
      oConnect := &("SR_ORACLE2()")
      oConnect:lQueryOnly := .T.
#endif
      Exit
   Case CONNECT_MYSQL_QUERY_ONLY
      oConnect := &("SR_MYSQL()")
      oConnect:lQueryOnly := .T.
      Exit
   Case CONNECT_POSTGRES_QUERY_ONLY
#ifndef MYSQLRDD
      oConnect := &("SR_PGS()")
      oConnect:lQueryOnly := .T.
#endif
      Exit
   Case CONNECT_FIREBIRD_QUERY_ONLY
#ifndef MYSQLRDD
      oConnect := &("SR_FIREBIRD()")
      oConnect:lQueryOnly := .T.
#endif
      Exit
   //CASE CONNECT_MARIA_QUERY_ONLY (deprecated)
   Case CONNECT_MARIADB_QUERY_ONLY
#ifndef MYSQLRDD
      //oConnect := &("SR_MARIA()") (deprecated)
      oConnect := &("SR_MARIADB()")
      oConnect:lQueryOnly := .T.
#endif
      Exit
   SR_OTHERWISE
      SR_MsgLogFile("Invalid connection type in SR_AddConnection() :" + Str(nType))
#ifndef __XHARBOUR__
      hb_mutexunlock(s_mutex)
#endif
      Return -1
   EndSwitch

   IF HB_IsObject(oConnect)
      oConnect:Connect("", cUser, cPassword, 1, cOwner, 4000, .F., cDSN, 50, "ANSI", 0, 0, 0, lCounter, lAutoCommit, ;
         nTimeout)
   ELSE
      SR_MsgLogFile("Invalid connection type in SR_AddConnection() :" + Str(nType))
#ifndef __XHARBOUR__
      hb_mutexunlock(s_mutex)
#endif
      Return -1
   ENDIF

   IF oConnect:nSystemID != 0 .AND. oConnect:nSystemID != NIL

      oConnect:nConnectionType := nType

      // Create other connections to the database

      IF nType < CONNECT_NOEXLOCK
         oConnect:oSqlTransact := oConnect2:Connect("", cUser, cPassword, 1, cOwner, 4000, .F., cDSN, 50, "ANSI", ;
            0, 0, 0, .T., lAutoCommit, nTimeout)
         oConnect2:nConnectionType := nType
      ELSEIF nType < CONNECT_QUERY_ONLY
         lNoSetEnv := .F.
      ELSE
         lNoSetEnv := .T.
      ENDIF

      // ToDo: Add MUTEX here
      AAdd(s_aConnections, oConnect)
      nRet := Len(s_aConnections)

      IF s_nActiveConnection == NIL .OR. s_nActiveConnection == 0
         s_nActiveConnection := nRet
      ENDIF

      oConnect:nID := nRet

      IF !lNoSetEnv
         IF Empty(SR_SetEnvSQLRDD(oConnect))
#ifndef __XHARBOUR__
            hb_mutexunlock(s_mutex)
#endif
            Return -1
         ENDIF
      ELSE
         IF Empty(SR_SetEnvMinimal(oConnect))
#ifndef __XHARBOUR__
            hb_mutexunlock(s_mutex)
#endif
            Return -1
         ENDIF
      ENDIF

      SR_ReloadFieldModifiers(oConnect)

      IF !("DB2/400" $ oConnect:cSystemName)
         IF !lAutoCommit
            oConnect:SetOptions(SQL_AUTOCOMMIT, SQL_AUTOCOMMIT_OFF)
            IF nType < CONNECT_QUERY_ONLY
               oConnect2:SetOptions(SQL_AUTOCOMMIT, SQL_AUTOCOMMIT_OFF)
            ENDIF
         ENDIF
      ELSE
         oConnect:SetOptions(SQL_AUTOCOMMIT, SQL_AUTOCOMMIT_ON)
         IF nType < CONNECT_QUERY_ONLY
            oConnect2:SetOptions(SQL_AUTOCOMMIT, SQL_AUTOCOMMIT_ON)
         ENDIF
      ENDIF

   ENDIF

#ifndef __XHARBOUR__
   hb_mutexunlock(s_mutex)
#endif

Return nRet

//----------------------------------------------------------------------------//

FUNCTION SR_ReloadFieldModifiers(oConnect)

#ifdef SQLRDD_TOPCONN

   Local aRet := {}
   Local aFlds := {}
   Local aField
   Local cLast

   IF oConnect:Exec("SELECT FIELD_TABLE, FIELD_NAME, FIELD_TYPE, FIELD_PREC, FIELD_DEC FROM TOP_FIELD WHERE FIELD_TYPE != 'X' ORDER BY FIELD_TABLE, FIELD_NAME", .F., .T., @aRet) == SQL_SUCCESS
      oConnect:aFieldModifier := {=>}
      hb_HAllocate(oConnect:aFieldModifier, 10000)
      oConnect:nTCCompat := 2
      IF Len(aRet) > 0
         cLast := aRet[1, 1]
         For Each aField In aRet
            IF aField[1] != cLast
               IF "." $ cLast
                  cLast := Upper(SubSTr(cLast, At(".", cLast) + 1))
               ENDIF
               oConnect:aFieldModifier[AllTrim(cLast)] := aFlds
               aFlds := {}
               cLast := aField[1]
            ENDIF
            AAdd(aFlds, {aField[2], aField[3], aField[4], aField[5]})
         Next
         IF "." $ cLast
            cLast := Upper(SubStr(cLast, At(".", cLast) + 1))
         ENDIF
         oConnect:aFieldModifier[AllTrim(cLast)] := aFlds
      ENDIF
   ELSE
      oConnect:Commit()
   ENDIF
#else
   HB_SYMBOL_UNUSED(oConnect)
#endif

Return NIL

//----------------------------------------------------------------------------//

Static Function SR_SetEnvSQLRDD(oConnect)

   Local aRet := {}
   Local cRet := ""
   Local i
   Local oCnn
   Local cStartingVersion
   //Local cSql (variable not used)
   Local lOld

   HB_SYMBOL_UNUSED(cRet)

   For i := 1 To 2

      IF i == 1
         oCnn := oConnect
      ELSEIF i == 2
         IF oConnect:oSqlTransact == NIL
            Exit
         ENDIF
         oCnn := oConnect:oSqlTransact
      ENDIF

#if 0
      // Select disabled. Table 'SQ_NRECNO' do not exist.
      IF SR_UseSequences() .AND. i == 1
         aRet := {}
         oCnn:Exec("SELECT * FROM SQ_NRECNO", .F., .T., @aRet)
         oCnn:Commit()
      ENDIF
#endif
      oCnn:Exec("SET CLIENT_ENCODING to 'LATIN1'", .F., .T., @aRet)
      oCnn:Exec("SET xmloption to 'DOCUMENT'", .F., .T., @aRet)
      // Locking system housekeeping
      oCnn:Exec("DELETE FROM " + SR_GetToolsOwner() + ;
         "SR_MGMNTLOCKS WHERE SPID_ = (select pg_backend_pid()) OR SPID_ NOT IN (select pg_stat_get_backend_pid(pg_stat_get_backend_idset()))", .F.)
      oCnn:Commit()
   Next i

   // check for the control tables
   aRet := {}
   oConnect:Exec("SELECT VERSION_, SIGNATURE_ FROM " + SR_GetToolsOwner() + "SR_MGMNTVERSION", .F., .T., @aRet)

   IF Len(aRet) > 0
      cStartingVersion := AllTrim(aRet[1, 1])
   ELSE
      cStartingVersion := ""
   ENDIF

   IF cStartingVersion < "MGMNT 1.02"
      // Only use BASIC types and commands to be 100% darabase independent
      oConnect:Commit()
      oConnect:Exec("DROP TABLE " + SR_GetToolsOwner() + "SR_MGMNTVERSION", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE TABLE " + SR_GetToolsOwner() + ;
         "SR_MGMNTVERSION (VERSION_ CHAR(20), SIGNATURE_ CHAR(20))", .F.)
      oConnect:Commit()

      oConnect:Exec("INSERT INTO " + SR_GetToolsOwner() + "SR_MGMNTVERSION (VERSION_, SIGNATURE_) VALUES ('" + ;
         HB_SR__MGMNT_VERSION + "', '" + DToS(Date()) + " " + Time() + "')", .T.)
      oConnect:Commit()
      oConnect:Exec("DROP TABLE " + SR_GetToolsOwner() + "SR_MGMNTINDEXES", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE TABLE " + SR_GetToolsOwner() + "SR_MGMNTINDEXES (TABLE_ CHAR(50), SIGNATURE_ CHAR(20), IDXNAME_ CHAR(64), PHIS_NAME_ CHAR(64), IDXKEY_ VARCHAR(254), IDXFOR_ VARCHAR(254), IDXCOL_ CHAR(3), TAG_ CHAR(30), TAGNUM_ CHAR(6) )", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE " + " " + " INDEX " + ;
         "" + "SR_MGMNTINDEX01 ON " + ;
         SR_GetToolsOwner() + "SR_MGMNTINDEXES ( TABLE_ )", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE INDEX " + "" + ;
         "SR_MGMNTINDEX02 ON " + SR_GetToolsOwner() + "SR_MGMNTINDEXES ( IDXNAME_ )", .F.)
      oConnect:Commit()
      oConnect:Exec("DROP TABLE " + SR_GetToolsOwner() + "SR_MGMNTTABLES", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE TABLE " + SR_GetToolsOwner() + "SR_MGMNTTABLES (TABLE_ CHAR(50), SIGNATURE_ CHAR(20), CREATED_ CHAR(20), TYPE_ CHAR(30), REGINFO_ CHAR(15))", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE " + " " + " INDEX " + ;
         "" + "SR_MGMNTTABLES01 ON " + SR_GetToolsOwner() + "SR_MGMNTTABLES ( TABLE_ )", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE TABLE " + SR_GetToolsOwner() + "SR_MGMNTCONSTRAINTS ( SOURCETABLE_ CHAR(50), TARGETTABLE_ CHAR(50), CONSTRNAME_ CHAR(50), CONSTRTYPE_ CHAR(2) )", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE " + " " + " INDEX " + ;
         "" + "SR_MGMNTCONSTRAINTS01 ON " + ;
         SR_GetToolsOwner() + "SR_MGMNTCONSTRAINTS ( SOURCETABLE_, CONSTRNAME_ )", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE TABLE " + SR_GetToolsOwner() + "SR_MGMNTCONSTRSRCCOLS ( SOURCETABLE_ CHAR(50), CONSTRNAME_ CHAR(50), ORDER_ CHAR(02), SOURCECOLUMN_ CHAR(50) )", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE " + " " + " INDEX " + ;
         "" + "SR_MGMNTCONSTRSRCCOLS01 ON " + ;
         SR_GetToolsOwner() + "SR_MGMNTCONSTRSRCCOLS ( SOURCETABLE_, CONSTRNAME_, ORDER_ )", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE TABLE " + SR_GetToolsOwner() + "SR_MGMNTCONSTRTGTCOLS ( SOURCETABLE_ CHAR(50), CONSTRNAME_ CHAR(50), ORDER_ CHAR(02), TARGETCOLUMN_ CHAR(50) )", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE " + " " + " INDEX " + ;
         "" + "SR_MGMNTCONSTRTGTCOLS01 ON " + ;
         SR_GetToolsOwner() + "SR_MGMNTCONSTRTGTCOLS ( SOURCETABLE_, CONSTRNAME_, ORDER_ )", .F.)

      // Caché - should add dual table ,like Oracle

      cRet := HB_SR__MGMNT_VERSION

   ELSEIF cStartingVersion < "MGMNT 1.03"

      oConnect:Commit()
      oConnect:Exec("DROP TABLE " + SR_GetToolsOwner() + "SR_MGMNTTABLES", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE TABLE " + SR_GetToolsOwner() + "SR_MGMNTTABLES (TABLE_ CHAR(50), SIGNATURE_ CHAR(20), CREATED_ CHAR(20), TYPE_ CHAR(30), REGINFO_ CHAR(15))", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE INDEX " + "" + ;
         "SR_MGMNTTABLES01 ON " + SR_GetToolsOwner() + "SR_MGMNTTABLES ( TABLE_ )", .F.)
      oConnect:Commit()
      oConnect:Exec("UPDATE " + SR_GetToolsOwner() + "SR_MGMNTVERSION SET VERSION_ = '" + HB_SR__MGMNT_VERSION + "'")
      oConnect:Commit()

      cRet := HB_SR__MGMNT_VERSION
   ELSE
      cRet := aRet[1, 1]
   ENDIF

   IF cStartingVersion < "MGMNT 1.65"

      oConnect:Commit()
      oConnect:Exec("DROP TABLE " + SR_GetToolsOwner() + "SR_MGMNTLOCKS", .F.)
      oConnect:Commit()
      oConnect:Exec("DROP TABLE " + SR_GetToolsOwner() + "SR_MGMNTLTABLES", .F.) // Table REMOVED from SQLRDD catalogs
      oConnect:Commit()

      oConnect:Exec("CREATE TABLE " + SR_GetToolsOwner() + ;
         "SR_MGMNTLOCKS (LOCK_ CHAR(250) NOT NULL UNIQUE, WSID_ CHAR(250) NOT NULL, SPID_ NUMERIC(6), LOGIN_TIME_ TIMESTAMP )", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE " + " " + " INDEX " + ;
         "" + "SR_MGMNTLOCKS01 ON " + ;
         SR_GetToolsOwner() + "SR_MGMNTLOCKS ( LOCK_, WSID_ )", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE INDEX " + "" + ;
         "SR_MGMNTLOCKS02 ON " + SR_GetToolsOwner() + "SR_MGMNTLOCKS ( WSID_, LOCK_ )", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE INDEX " + "" + ;
         "SR_MGMNTLOCKS03 ON " + SR_GetToolsOwner() + "SR_MGMNTLOCKS ( SPID_ )", .F.)
      oConnect:Commit()

      oConnect:Exec("UPDATE " + SR_GetToolsOwner() + "SR_MGMNTVERSION SET VERSION_ = '" + HB_SR__MGMNT_VERSION + "'")
      oConnect:Commit()

      cRet := HB_SR__MGMNT_VERSION
   ENDIF

   IF cStartingVersion < "MGMNT 1.50"

      oConnect:Commit()
      oConnect:Exec("CREATE TABLE " + SR_GetToolsOwner() + "SR_MGMNTLANG ( TABLE_ CHAR(50), COLUMN_ CHAR(50), TYPE_ CHAR(1), LEN_ CHAR(8), DEC_ CHAR(8) )", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE " + " " + " INDEX " + ;
         "" + "SR_MGMNTLANG01 ON " + ;
         SR_GetToolsOwner() + "SR_MGMNTLANG ( TABLE_, COLUMN_ )", .F.)
      oConnect:Commit()

      oConnect:Exec("UPDATE " + SR_GetToolsOwner() + "SR_MGMNTVERSION SET VERSION_ = '" + HB_SR__MGMNT_VERSION + "'")
      oConnect:Commit()

      cRet := HB_SR__MGMNT_VERSION
   ENDIF

   IF cStartingVersion < "MGMNT 1.60"

      oConnect:Commit()
      oConnect:Exec("CREATE TABLE " + SR_GetToolsOwner() + "SR_MGMNTCONSTRAINTS ( SOURCETABLE_ CHAR(50), TARGETTABLE_ CHAR(50), CONSTRNAME_ CHAR(50), CONSTRTYPE_ CHAR(2) )", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE INDEX " + "" + ;
         "SR_MGMNTCONSTRAINTS01 ON " + SR_GetToolsOwner() + "SR_MGMNTCONSTRAINTS ( SOURCETABLE_, CONSTRNAME_ )", .F.)

      oConnect:Commit()
      oConnect:Exec("CREATE TABLE " + SR_GetToolsOwner() + "SR_MGMNTCONSTRSRCCOLS ( SOURCETABLE_ CHAR(50), CONSTRNAME_ CHAR(50), ORDER_ CHAR(02), SOURCECOLUMN_ CHAR(50) )", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE INDEX " + "" + ;
         "SR_MGMNTCONSTRSRCCOLS01 ON " + SR_GetToolsOwner() + ;
         "SR_MGMNTCONSTRSRCCOLS ( SOURCETABLE_, CONSTRNAME_, ORDER_ )", .F.)

      oConnect:Commit()
      oConnect:Exec("CREATE TABLE " + SR_GetToolsOwner() + "SR_MGMNTCONSTRTGTCOLS ( SOURCETABLE_ CHAR(50), CONSTRNAME_ CHAR(50), ORDER_ CHAR(02), TARGETCOLUMN_ CHAR(50) )", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE INDEX " + "" + ;
         "SR_MGMNTCONSTRTGTCOLS01 ON " + SR_GetToolsOwner() + ;
         "SR_MGMNTCONSTRTGTCOLS ( SOURCETABLE_, CONSTRNAME_, ORDER_ )", .F.)

      oConnect:Commit()
      oConnect:Exec("UPDATE " + SR_GetToolsOwner() + "SR_MGMNTVERSION SET VERSION_ = '" + HB_SR__MGMNT_VERSION + "'")
      oConnect:Commit()

      cRet := HB_SR__MGMNT_VERSION

   ENDIF

   IF cStartingVersion < "MGMNT 1.67"
      cRet := HB_SR__MGMNT_VERSION
   ENDIF

   // MISSING: Add columns to SR_MGMNTINDEXES ( ordfor(), ordkey() )

   IF cStartingVersion < "MGMNT 1.72"

      lOld := SR_UseDeleteds(.F.)

      DBCreate("SR_MGMNTLOGCHG", { { "SPID_",        "N", 12, 0 }, ;
                                   { "WPID_",        "N", 12, 0 }, ;
                                   { "TYPE_",        "C",  2, 0 }, ;
                                   { "APPUSER_",     "C", 50, 0 }, ;
                                   { "TIME_",        "C", 25, 0 }, ;
                                   { "QUERY_",       "M", 10, 0 }, ;
                                   { "CALLSTACK_",   "C", 1000, 0}, ;
                                   { "SITE_",        "C", 20, 0 }, ;
                                   { "CONTROL_",     "C", 50, 0 }, ;
                                   { "COST_",        "N", 12, 0 } }, "SQLRDD")

      USE SR_MGMNTLOGCHG EXCLUSIVE VIA "SQLRDD" NEW
      //ordCreate("SR_MGMNTLOGCHG", "001", "SPID_ + WPID_")
      //ordCreate("SR_MGMNTLOGCHG", "002", "APPUSER_ + WPID_")
      //ordCreate("SR_MGMNTLOGCHG", "003", "TIME_ + SITE_")
      //ordCreate("SR_MGMNTLOGCHG", "004", "TYPE_ + SPID_")
      USE

      SR_UseDeleteds(lOld)

#if 0
      oConnect:Exec("CREATE TABLE " + SR_GetToolsOwner() + "SR_MGMNTLOGCHG (SPID_ NUMERIC(12) NOT NULL, WPID_ NUMERIC(12), TYPE_ CHAR(2), APPUSER_ CHAR(50), TIME_ CHAR(16), QUERY_ TEXT, CALLSTACK_ TEXT, SITE_ CHAR(10), FREE1_ CHAR(50) )", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE INDEX " + "" + "SR_MGMNTLOGCHG01 ON " + SR_GetToolsOwner() + "SR_MGMNTLOGCHG ( SPID_, WPID_ )", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE INDEX " + "" + "SR_MGMNTLOGCHG02 ON " + SR_GetToolsOwner() + "SR_MGMNTLOGCHG ( APPUSER_, SPID_ )", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE INDEX " + "" + "SR_MGMNTLOGCHG03 ON " + SR_GetToolsOwner() + "SR_MGMNTLOGCHG ( TIME_, SITE_ )", .F.)
      oConnect:Commit()
      oConnect:Exec("CREATE INDEX " + "" + "SR_MGMNTLOGCHG04 ON " + SR_GetToolsOwner() + "SR_MGMNTLOGCHG ( TYPE_, TIME_ )", .F.)
      oConnect:Commit()
#endif

      oConnect:Exec("UPDATE " + SR_GetToolsOwner() + "SR_MGMNTVERSION SET VERSION_ = '" + HB_SR__MGMNT_VERSION + "'")
      oConnect:Commit()

      cRet := HB_SR__MGMNT_VERSION

   ENDIF

   oConnect:cMgmntVers := cRet

   // Setup multilang hash

   SR_ReloadMLHash(oConnect)

Return cRet

//----------------------------------------------------------------------------//

Static Function SR_SetEnvMinimal(oConnect)

   Local aRet := {}
   Local cRet := "0"
   Local oCnn

   oCnn := oConnect

   oCnn:Exec("SET CLIENT_ENCODING to 'SQL_ASCII'", .F., .T., @aRet)
   oCnn:Commit()

Return cRet

//----------------------------------------------------------------------------//

FUNCTION SR_ReloadMLHash(oConnect)

   Local aRet := {}
   Local aCol

   oConnect:Exec("SELECT TABLE_ , COLUMN_, TYPE_, LEN_, DEC_ FROM " + SR_GetToolsOwner() + ;
      "SR_MGMNTLANG", .F., .T., @aRet)
   oConnect:Commit()

   s_hMultilangColumns := hb_Hash()
   hb_HAllocate(s_hMultilangColumns, Max(10, Len(aRet)))

   For Each aCol In aRet
      s_hMultilangColumns[aCol[1] + aCol[2]] := aCol
   Next

Return NIL

//----------------------------------------------------------------------------//

FUNCTION SR_AddToMLHash(aField)

   s_hMultilangColumns[PadR(aField[1], 50) + PadR(aField[2], 50)] := aField

Return NIL

//----------------------------------------------------------------------------//

FUNCTION SR_GetMLHash(cTab, cCol)

   Local cKey := PadR(Upper(cTab), 50) + PadR(Upper(cCol), 50)
   Local nPos := hb_HPos(s_hMultilangColumns, cKey)

   IF nPos > 0
      Return hb_HValueAt(s_hMultilangColumns, nPos)
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

FUNCTION SR_ErrorOnGotoToInvalidRecord(l)

   Local lOld := s_lErrorOnGotoToInvalidRecord

   IF l != NIL
      s_lErrorOnGotoToInvalidRecord := l
   ENDIF

Return lOld

//----------------------------------------------------------------------------//

FUNCTION SR_UseNullsFirst(l)

   Local lOld := s_lUseNullsFirst

   IF l != NIL
      s_lUseNullsFirst := l
   ENDIF

Return lOld

//----------------------------------------------------------------------------//

FUNCTION SR_TblMgmnt()
Return s_lTblMgmnt

//----------------------------------------------------------------------------//

FUNCTION SR_SetTblMgmnt(lOpt)

   Local lOld := s_lTblMgmnt

   s_lTblMgmnt := lOpt

Return lOld

//----------------------------------------------------------------------------//

FUNCTION SR_EvalFilters(lEval)

   Local lOld := s_EvalFilters

   If lEval != NIL
      s_EvalFilters := lEval
   EndIf

Return lOld

//----------------------------------------------------------------------------//

FUNCTION SR_RecnoName(cName)

   Local cOld := s_RecnoName

   IF cName != NIL
      s_RecnoName := Upper(AllTrim(cName))
   ENDIF

Return cOld

//----------------------------------------------------------------------------//

FUNCTION SR_MaxRowCache(n)

   Local cOld := s_nMaxRowCache

   IF n != NIL
      s_nMaxRowCache := n
   ENDIF

Return cOld

//----------------------------------------------------------------------------//

FUNCTION SR_FetchSize(n)

   Local cOld := s_nFetchSize

   IF n != NIL
      s_nFetchSize := n
   ENDIF

Return cOld

//----------------------------------------------------------------------------//

FUNCTION SR_DeletedName(cName)

   Local cOld := s_DeletedName

   IF cName != NIL
      s_DeletedName := Upper(AllTrim(cName))
   ENDIF

Return cOld

//----------------------------------------------------------------------------//

FUNCTION SR_ExistTable(cTableName, cOwner, oCnn)

   Local cFileName
   Local nRet
   Local aRet

   DEFAULT oCnn TO SR_GetConnection()
   aRet := Eval(SR_GetTableInfoBlock(), cTableName)

   IF cOwner == NIL
      cOwner := aRet[SR_TABLE_INFO_OWNER_NAME]
      IF !Empty(SR_GetGlobalOwner())
         cOwner := AllTrim(SR_GetGlobalOwner())
      ELSEIF !Empty(oCnn:cOwner)
         cOwner := AllTrim(oCnn:cOwner)
      ELSEIF cOwner == NIL
         cOwner := ""
      ENDIF
   ENDIF

   IF (!Empty(cOwner)) .AND. Right(cOwner, 1) != "."
      cOwner += "."
   ENDIF

   cFileName := SR_ParseFileName(AllTrim(aRet[SR_TABLE_INFO_TABLE_NAME]))

   IF oCnn:oSqlTransact == NIL
      nRet := oCnn:Exec("SELECT * FROM " + cOwner + SR_DBQUALIFY(cFileName, oCnn:nSystemID) + " WHERE 0 = 2", .F.)
      oCnn:Commit()
   ELSE
      nRet := oCnn:oSqlTransact:Exec("SELECT * FROM " + cOwner + SR_DBQUALIFY(cFileName, oCnn:nSystemID) + " WHERE 0 = 2", .F.)
      oCnn:oSqlTransact:Commit()
   ENDIF

   IF nRet == SQL_SUCCESS .OR. nRet == SQL_SUCCESS_WITH_INFO .OR. nRet == SQL_NO_DATA_FOUND
      Return .T.
   ENDIF

Return .F.

//----------------------------------------------------------------------------//

FUNCTION SR_ExistIndex(cIndexName, cOwner)

   Local oCnn
   Local nRet
   Local aRet := {}

   HB_SYMBOL_UNUSED(cOwner)

   oCnn := SR_GetConnection()

   aRet := Eval(SR_GetIndexInfoBlock(), cIndexName)
   ASize(aRet, SR_TABLE_INFO_SIZE)

   cIndexName := SR_ParseFileName(aRet[SR_TABLE_INFO_TABLE_NAME])

   aRet := {}
   nRet := oCnn:Exec("SELECT * FROM " + SR_GetToolsOwner() + "SR_MGMNTINDEXES WHERE IDXNAME_ = '" + ;
      Upper(AllTrim(cIndexName)) + "'", .F., .T., @aRet)

   IF (nRet == SQL_SUCCESS .OR. nRet == SQL_SUCCESS_WITH_INFO) .AND. Len(aRet) > 0
      Return .T.
   ENDIF

Return .F.

//----------------------------------------------------------------------------//

FUNCTION SR_File(cTableName)

   Local cTbl := Lower(cTableName)

   Do Case
   Case ".dbf" $ cTbl .OR. ".dbt" $ cTbl
      Return SR_ExistTable(cTableName)
   Case ".ntx" $ cTbl .OR. ".cdx" $ cTbl
      Return SR_ExistIndex(cTableName)
   EndCase

Return SR_ExistTable(cTableName) .OR. SR_ExistIndex(cTableName)

//----------------------------------------------------------------------------//

FUNCTION SR_EndConnection(nConnection)

   Local oCnn
   Local uRet

#ifndef __XHARBOUR__
   hb_mutexlock(s_mutex)
#endif

   DEFAULT nConnection TO s_nActiveConnection

   SR_CheckConnection(nConnection)

   IF nConnection > Len(s_aConnections) .OR. nConnection == 0 .OR. nConnection < 0
#ifndef __XHARBOUR__
      hb_mutexunlock(s_mutex)
#endif
      Return NIL
   ENDIF

   oCnn := s_aConnections[nConnection]

   IF nConnection == Len(s_aConnections)
      ASize(s_aConnections, Len(s_aConnections) - 1)
   ELSE
      s_aConnections[nConnection] := NIL
   ENDIF

   IF oCnn != NIL
      IF oCnn:oSqlTransact != NIL
         oCnn:oSqlTransact:RollBack()
         oCnn:oSqlTransact:end()
      ENDIF
      uRet := oCnn:end()
   ENDIF

   s_nActiveConnection := Len(s_aConnections)

#ifndef __XHARBOUR__
   hb_mutexunlock(s_mutex)
#endif

Return uRet

//----------------------------------------------------------------------------//

FUNCTION SR_GetConnectionInfo(nConnection, nInfo)

   Local oCnn

   DEFAULT nConnection TO s_nActiveConnection
   SR_CheckConnection(nConnection)
   oCnn := SR_GetConnection()

   Switch nInfo
   Case SQL_DBMS_NAME
      Return oCnn:cTargetDB
   Case SQL_DBMS_VER
      Return oCnn:cSystemVers
   EndSwitch

Return ""

//----------------------------------------------------------------------------//

FUNCTION SR_StartLog(nConnection)

   DEFAULT nConnection TO s_nActiveConnection
   SR_CheckConnection(nConnection)
   s_aConnections[nConnection]:lTraceToDBF := .T.
   IF s_aConnections[nConnection]:oSqlTransact != NIL
      s_aConnections[nConnection]:oSqlTransact:lTraceToDBF := .T.
   ENDIF

Return .T.

//----------------------------------------------------------------------------//

FUNCTION SR_StartTrace(nConnection)

   DEFAULT nConnection TO s_nActiveConnection
   SR_CheckConnection(nConnection)
   s_aConnections[nConnection]:lTraceToScreen := .T.
   IF s_aConnections[nConnection]:oSqlTransact != NIL
      s_aConnections[nConnection]:oSqlTransact:lTraceToScreen := .T.
   ENDIF

Return .T.

//----------------------------------------------------------------------------//

FUNCTION SR_StopLog(nConnection)

   DEFAULT nConnection TO s_nActiveConnection
   SR_CheckConnection(nConnection)
   s_aConnections[nConnection]:lTraceToDBF := .F.
   IF s_aConnections[nConnection]:oSqlTransact != NIL
      s_aConnections[nConnection]:oSqlTransact:lTraceToDBF := .F.
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

FUNCTION SR_StopTrace(nConnection)

   DEFAULT nConnection TO s_nActiveConnection
   SR_CheckConnection(nConnection)
   s_aConnections[nConnection]:lTraceToScreen := .F.
   IF s_aConnections[nConnection]:oSqlTransact != NIL
      s_aConnections[nConnection]:oSqlTransact:lTraceToScreen := .F.
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

FUNCTION SR_SetTimeTrace(nConnection, nMilisseconds)

   Local nOld

   DEFAULT nConnection TO s_nActiveConnection
   SR_CheckConnection(nConnection)
   DEFAULT nMilisseconds TO s_aConnections[nConnection]:nTimeTraceMin
   nOld := s_aConnections[nConnection]:nTimeTraceMin
   s_aConnections[nConnection]:nTimeTraceMin := nMilisseconds

   HB_SYMBOL_UNUSED(nOld)

Return NIL

//----------------------------------------------------------------------------//

Procedure SR_End()

   Do While Len(s_aConnections) > 0
      SR_EndConnection(Len(s_aConnections))
   EndDo

Return

//----------------------------------------------------------------------------//

FUNCTION _SR_UnRegister(oWA)

   Local aActiveWAs
   Local n

   aActiveWAs := oWa:oSql:oHashActiveWAs:Find(oWA:cFileName)

   IF HB_IsArray(aActiveWAs)
      Do While (n := AScan(aActiveWAs, {|x|x:nThisArea == oWA:nThisArea})) > 0
         ADel(aActiveWAs, n)
         ASize(aActiveWAs, Len(aActiveWAs) - 1)
      EndDo
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

FUNCTION _SR_Register(oWA)

   Local aActiveWAs

   aActiveWAs := oWa:oSql:oHashActiveWAs:Find(oWA:cFileName)

   IF HB_IsArray(aActiveWAs)
      AAdd(aActiveWAs, oWA)
   ELSE
      oWa:oSql:oHashActiveWAs:Insert(oWA:cFileName, {oWA})
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

FUNCTION _SR_ScanExec(oWA, bExpr)

   Local aActiveWAs := oWa:oSql:oHashActiveWAs:Find(oWA:cFileName)

   IF HB_IsArray(aActiveWAs)
      AEval(aActiveWAs, bExpr)
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

FUNCTION _SR_ScanExecAll(bExpr)

   SR_GetConnection():oHashActiveWAs:Haeval(bExpr)

Return NIL

//----------------------------------------------------------------------------//

FUNCTION SR_GetUniqueSystemID()

   Local i1
   Local i2

   i1 := HB_RANDOMINT(1, 99999999 )
   i2 := HB_RANDOMINT(1, 99999999 )

Return AllTrim(SR_Val2Char(SR_GetCurrInstanceID())) + "__" + StrZero(i1, 8) + "__" + StrZero(i2, 8)

//----------------------------------------------------------------------------//

FUNCTION SR_GetInternalID()

   Local i1
   Local i2

   IF s_cIntenalID != NIL
      Return s_cIntenalID
   ENDIF

   i1 := HB_RANDOMINT(1, 99999999 )
   i2 := HB_RANDOMINT(1, 99999999 )

   s_cIntenalID := AllTrim(SR_Val2Char(SR_GetCurrInstanceID())) + "__" + StrZero(i1, 8) + "__" + StrZero(i2, 8)

Return s_cIntenalID

//----------------------------------------------------------------------------//

FUNCTION SR_SetCollation(cName)

   Local cOld := s_cCollation

   IF HB_IsChar(cName)
      s_cCollation := cName
   ENDIF

Return cOld

//----------------------------------------------------------------------------//

FUNCTION SR_DropIndex(cIndexName, cOwner)

   Local oCnn
   Local cFileName
   Local nRet
   Local aRet := {}
   Local cPhisicalName
   Local aIndex
   Local cIdxName
   Local oWA
   Local lTag := .F.
   Local cIndex
   Local ctempIndex := ""

   HB_SYMBOL_UNUSED(ctempIndex)

   oCnn := SR_GetConnection()

   aRet := Eval(SR_GetIndexInfoBlock(), cIndexName)
   ctempIndex := cIndexName
   cIndexName := SR_ParseFileName(AllTrim(aRet[SR_TABLE_INFO_TABLE_NAME]))

   IF cOwner == NIL
      cOwner := aRet[SR_TABLE_INFO_OWNER_NAME]
      IF !Empty(SR_GetGlobalOwner())
         cOwner := AllTrim(SR_GetGlobalOwner())
      ELSEIF !Empty(oCnn:cOwner)
         cOwner := AllTrim(oCnn:cOwner)
      ELSEIF cOwner == NIL
         cOwner := ""
      ENDIF
   ENDIF

   IF (!Empty(cOwner)) .AND. Right(cOwner, 1) != "."
      cOwner += "."
   ENDIF

   aRet := {}
   nRet := oCnn:Exec("SELECT TABLE_, PHIS_NAME_, IDXNAME_, IDXCOL_, IDXFOR_, IDXKEY_ FROM " + SR_GetToolsOwner() + ;
      "SR_MGMNTINDEXES WHERE IDXNAME_ = '" + Upper(AllTrim(cIndexName)) + "'", .F., .T., @aRet)
   IF (nRet == SQL_SUCCESS .OR. nRet == SQL_SUCCESS_WITH_INFO) .AND. Len(aRet) == 0
      // Index does not exist
      aRet := {}
      nRet := oCnn:Exec("SELECT TABLE_, PHIS_NAME_, IDXNAME_, IDXCOL_, IDXFOR_, IDXKEY_ FROM " + SR_GetToolsOwner() + ;
         "SR_MGMNTINDEXES WHERE PHIS_NAME_ = '" + Upper(AllTrim(cIndexName)) + "'", .F., .T., @aRet)
      IF (nRet == SQL_SUCCESS .OR. nRet == SQL_SUCCESS_WITH_INFO) .AND. Len(aRet) == 0
         aRet := {}
         nRet := oCnn:Exec("SELECT TABLE_, PHIS_NAME_, IDXNAME_, IDXCOL_, IDXFOR_, IDXKEY_ FROM " + ;
            SR_GetToolsOwner() + "SR_MGMNTINDEXES WHERE TAG_ = '" + AllTrim(ctempIndex) + "'", .F., .T., @aRet)
         IF (nRet == SQL_SUCCESS .OR. nRet == SQL_SUCCESS_WITH_INFO) .AND. Len(aRet) == 0
            Return .F.
         ELSE
            lTag := .T.
         ENDIF
      ENDIF
   ENDIF

   cFileName := RTrim(aRet[1, 1])
   cIndex := RTrim(aRet[1, 2])
   cIdxName := RTrim(aRet[1, 3])
   IF lTag
      oCnn:Exec("DELETE FROM " + SR_GetToolsOwner() + "SR_MGMNTINDEXES WHERE TABLE_ = '" + cFileName + ;
         "' AND PHIS_NAME_ = '" + cIndex + "'" + IIf(oCnn:lComments, " /* Wipe index info */", ""), .F.)
   ELSE
      oCnn:Exec("DELETE FROM " + SR_GetToolsOwner() + "SR_MGMNTINDEXES WHERE TABLE_ = '" + cFileName + ;
         "' AND IDXNAME_ = '" + cIdxName + "'" + IIf(oCnn:lComments, " /* Wipe index info */", ""), .F.)
   ENDIF
   oCnn:Commit()

   For Each aIndex In aRet
      cPhisicalName := RTrim(aIndex[2])

      oCnn:Exec("DROP INDEX " + cPhisicalName + IIf(oCnn:lComments, " /* DROP Index */", ""), .F.)

      IF (!Empty(aIndex[4])) .OR. SubStr(aIndex[5], 1, 1) == "#"
         USE (cFileName) NEW VIA "SQLRDD" ALIAS "TEMPDROPCO" exclusive
         oWA := TEMPDROPCO->(dbInfo(DBI_INTERNAL_OBJECT))

         IF !Empty(aIndex[4])
            oWA:DropColumn("INDKEY_" + AllTrim(aIndex[4]), .F.)
         ENDIF
         IF SubStr(aIndex[5], 1, 1) == "#"
            oWA:DropColumn("INDFOR_" + SubStr(aIndex[5], 2, 3), .F.)
         ENDIF

         TEMPDROPCO->(DBCloseArea())
      ENDIF
   Next

   oCnn:Commit()
   SR_CleanTabInfoCache()

Return .T.

//----------------------------------------------------------------------------//

FUNCTION SR_DropTable(cFileName, cOwner)

   Local oCnn
   Local lRet
   Local aRet //:= {} (value not used)
   Local cTemp1
   Local cTemp2
   Local cTemp3

   oCnn := SR_GetConnection()

   aRet := Eval(SR_GetTableInfoBlock(), cFileName)
   cFileName := SR_ParseFileName(AllTrim(aRet[SR_TABLE_INFO_TABLE_NAME]))

   IF cOwner == NIL
      cOwner := aRet[SR_TABLE_INFO_OWNER_NAME]
      IF !Empty(SR_GetGlobalOwner())
         cOwner := AllTrim(SR_GetGlobalOwner())
      ELSEIF !Empty(oCnn:cOwner)
         cOwner := AllTrim(oCnn:cOwner)
      ELSEIF cOwner == NIL
         cOwner := ""
      ENDIF
   ENDIF

   IF (!Empty(cOwner)) .AND. Right(cOwner, 1) != "."
      cOwner += "."
   ENDIF

   // Drop the table

   lRet := oCnn:Exec("DROP TABLE " + cOwner + SR_DBQUALIFY(cFileName, oCnn:nSystemID) + ;
      "" + ;
      IIf(oCnn:lComments, " /* drop table */", ""), .T.) == SQL_SUCCESS
   oCnn:Commit()

   IF lRet
      cTemp1 := SR_GetToolsOwner() // call SR_GetToolsOwner() only once
      cTemp2 := "'" + Upper(cFileName) + "'" // call Upper only once
      cTemp3 := IIf(oCnn:lComments, " /* Wipe table info */", "") // define the string only once
      oCnn:Exec("DELETE FROM " + cTemp1 + "SR_MGMNTINDEXES WHERE TABLE_ = " + ;
         cTemp2 + IIf(oCnn:lComments, " /* Wipe index info */", ""), .F.)
      oCnn:Commit()
      oCnn:Exec("DELETE FROM " + cTemp1 + "SR_MGMNTTABLES WHERE TABLE_ = " + ;
         cTemp2 + cTemp3, .F.)
      oCnn:Commit()
      oCnn:Exec("DELETE FROM " + cTemp1 + "SR_MGMNTLANG WHERE TABLE_ = " + ;
         cTemp2 + cTemp3, .F.)
      oCnn:Commit()
      oCnn:Exec("DELETE FROM " + cTemp1 + "SR_MGMNTCONSTRAINTS WHERE TABLE_ = " + ;
         cTemp2 + cTemp3, .F.)
      oCnn:Commit()
      oCnn:Exec("DELETE FROM " + cTemp1 + "SR_MGMNTCONSTRAINTS WHERE SOURCETABLE_ = " + ;
         cTemp2 + cTemp3, .F.)
      oCnn:Commit()
      oCnn:Exec("DELETE FROM " + cTemp1 + "SR_MGMNTCONSTRTGTCOLS WHERE SOURCETABLE_ = " + ;
         cTemp2 + cTemp3, .F.)
      oCnn:Commit()
      oCnn:Exec("DELETE FROM " + cTemp1 + "SR_MGMNTCONSTRSRCCOLS WHERE SOURCETABLE_ = " + ;
         cTemp2 + cTemp3, .F.)
      oCnn:Commit()
   ENDIF

Return lRet

//----------------------------------------------------------------------------//

FUNCTION SR_ListIndex(cFilename)

   Local oCnn
   Local nRet
   Local aRet := {}
   Local i

   oCnn := SR_GetConnection()

   aRet := Eval(SR_GetIndexInfoBlock(), cFilename)
   cFilename := SR_ParseFileName(AllTrim(aRet[SR_TABLE_INFO_TABLE_NAME]))

   aRet := {}
   nRet := oCnn:Exec("SELECT IDXNAME_,PHIS_NAME_,IDXKEY_,IDXFOR_,IDXCOL_,TAG_,TAGNUM_ FROM " + SR_GetToolsOwner() + ;
      "SR_MGMNTINDEXES WHERE TABLE_ = '" + AllTrim(Upper(cFilename)) + "'", .F., .T., @aRet)

   For i := 1 To Len(aRet)
      aRet[i, 1] := AllTrim(aRet[i, 1])
   Next i

   HB_SYMBOL_UNUSED(nRet)

Return aRet

//----------------------------------------------------------------------------//

FUNCTION SR_RenameTable(cTable, cNewName, cOwner)

   Local oCnn
   Local nRet
   Local aRet := {}
   Local lOk := .F.

   oCnn := SR_GetConnection()

   aRet := Eval(SR_GetTableInfoBlock(), cTable)
   cTable := SR_ParseFileName(AllTrim(aRet[SR_TABLE_INFO_TABLE_NAME]))

   IF cOwner == NIL
      cOwner := aRet[SR_TABLE_INFO_OWNER_NAME]
      IF !Empty(SR_GetGlobalOwner())
         cOwner := AllTrim(SR_GetGlobalOwner())
      ELSEIF !Empty(oCnn:cOwner)
         cOwner := AllTrim(oCnn:cOwner)
      ELSEIF cOwner == NIL
         cOwner := ""
      ENDIF
   ENDIF

   IF (!Empty(cOwner)) .AND. Right(cOwner, 1) != "."
      cOwner += "."
   ENDIF

   aRet := Eval(SR_GetTableInfoBlock(), cNewName)
   cNewName := SR_ParseFileName(AllTrim(aRet[SR_TABLE_INFO_TABLE_NAME]))

   aRet := {}
   nRet := oCnn:Exec("SELECT * FROM " + SR_GetToolsOwner() + "SR_MGMNTTABLES WHERE TABLE_ = '" + ;
      Upper(cTable) + "'", .F., .T., @aRet)
   IF (nRet == SQL_SUCCESS .OR. nRet == SQL_SUCCESS_WITH_INFO) .AND. Len(aRet) == 0
      // Table does not exist
      Return .F.
   ENDIF

   aRet := {}
   nRet := oCnn:Exec("SELECT * FROM " + SR_GetToolsOwner() + "SR_MGMNTTABLES WHERE TABLE_ = '" + ;
      Upper(cNewName) + "'", .F., .T., @aRet)
   HB_SYMBOL_UNUSED(nRet)
   IF Len(aRet) > 0
      // Destination EXISTS !!
      Return .F.
   ENDIF

   nRet := oCnn:Exec("ALTER TABLE " + cOwner + SR_DBQUALIFY(cTable + "_sq", oCnn:nSystemID) + ;
      " RENAME TO " + cOwner + SR_DBQUALIFY(cNewName+"_sq", oCnn:nSystemID), .F.)
   HB_SYMBOL_UNUSED(nRet)

   nRet := oCnn:Exec("ALTER TABLE " + cOwner + SR_DBQUALIFY(cTable, oCnn:nSystemID) + ;
      " RENAME TO " + cOwner + SR_DBQUALIFY(cNewName, oCnn:nSystemID), .F.)
   IF nRet == SQL_SUCCESS .OR. nRet == SQL_SUCCESS_WITH_INFO
      lOk := .T.
   ENDIF

   nRet := oCnn:Exec("ALTER TABLE " + cOwner + SR_DBQUALIFY(cNewName, oCnn:nSystemID) + ;
      " ALTER COLUMN " + SR_RecnoName() + " SET DEFAULT nextval('" + Lower(cNewName) + "_sq'::regclass)")
   HB_SYMBOL_UNUSED(nRet)

   IF lOk
      oCnn:Exec("UPDATE " + SR_GetToolsOwner() + "SR_MGMNTINDEXES SET TABLE_ = '" + cNewName + ;
         "' WHERE TABLE_ = '" + cTable + "'", .F.)
      oCnn:Exec("UPDATE " + SR_GetToolsOwner() + "SR_MGMNTTABLES SET TABLE_ = '" + cNewName + ;
         "' WHERE TABLE_ = '" + cTable + "'", .F.)
      oCnn:Commit()
   ENDIF

Return lOk

//----------------------------------------------------------------------------//

FUNCTION SR_ListTables(cOwner)

Return (SR_GetConnection()):ListCatTables(cOwner)

//----------------------------------------------------------------------------//

FUNCTION SR_ListCreatedTables()

   Local oCnn
   Local nRet
   Local aRet := {}
   Local aRet2 := {}

   oCnn := SR_GetConnection()
   nRet := oCnn:Exec("SELECT TABLE_ FROM " + SR_GetToolsOwner() + "SR_MGMNTTABLES", .F., .T., @aRet)

   AEval(aRet, {|x|AAdd(aRet2, AllTrim(x[1])) })

   HB_SYMBOL_UNUSED(nRet)

Return aRet2

//----------------------------------------------------------------------------//

FUNCTION SR_SetToolsOwner(cOwner)

   Local cOld := s_cToolsOwner
   Local oSql

   IF cOwner != NIL
      s_cToolsOwner := cOwner
      IF (!Empty(cOwner)) .AND. Right(s_cToolsOwner, 1) != "."
         s_cToolsOwner += "."
      ENDIF
   ELSE
      IF Empty(s_cToolsOwner)
         oSql := SR_GetConnection()
         IF !Empty(oSql:cOwner)
            Return oSql:cOwner
         ENDIF
      ENDIF
   ENDIF

Return cOld

//----------------------------------------------------------------------------//

FUNCTION SR_GetToolsOwner()

   Local oSql

   IF Empty(s_cToolsOwner)
      oSql := SR_GetConnection()
      IF !Empty(oSql:cOwner)
         Return oSql:cOwner
      ENDIF
   ENDIF

Return s_cToolsOwner

//----------------------------------------------------------------------------//

// SQLRDD Exclusive Lock management and Lock behavior
// --------------------------------------------------
//
// We use internally 2 different connections to manage locks.
// Connection information:
//
// 1 - Transactional connection (regular queries)
// 2 - Autocommit connection (used for counters and "one query" transactions)
//
// SetLocks function steps, using SQLRDD system table SR_MGMNTLOCKS:
//
// * For Microsoft SQL Server:
// ---------------------------
//
// At application startup, perform the following housekeeping routine:
//
// "DELETE FROM SR_MGMNTLOCKS WHERE SPID_ = @@SPID OR SPID_ + LOGIN_TIME_ NOT IN (SELECT SPID + LOGIN_TIME FROM MASTER.DBO.SYSPROCESSES)"
//
// 1 - Try to INSERT the string to be locked using connection 2; Commit;
// 2 - If success, LOCK is acquired
// 3 - If it fails, run housekeeping "DELETE FROM SR_MGMNTLOCKS WHERE SPID_ NOT IN (SELECT SPID FROM MASTER.DBO.SYSPROCESSES)"; Commit;
// 4 - Try INSERT again;
// 5 - If succefull, lock is acquired;
// 6 - If not succefull, lock is denied;
//
// * For Oracle:
// -------------
//
// Housekeeping expression is:
// "DELETE FROM SR_MGMNTLOCKS WHERE SPID_ = sys_context('USERENV','sessionid') OR SPID_ NOT IN (select "AUDSID" from v$session)"
//
// Step 3 query is:
// "DELETE FROM SR_MGMNTLOCKS WHERE SPID_ NOT IN (select "AUDSID" from v$session)"; Commit;
//
// * For Postgres:
// ---------------
//
// Housekeeping expression is:
// "DELETE FROM SR_MGMNTLOCKS WHERE SPID_ = (select pg_backend_pid()) OR SPID_ NOT IN (select pg_stat_get_backend_pid(pg_stat_get_backend_idset()))"
//
// Step 3 query is:
// "DELETE FROM SR_MGMNTLOCKS WHERE SPID_ NOT IN (select pg_stat_get_backend_pid(pg_stat_get_backend_idset()))"; Commit;
//
//
// ReleaseLocks function steps:
//
// 1 - Delete the line using connection 2; Commit;

//----------------------------------------------------------------------------//

FUNCTION SR_SetLocks(uLocks, oCnn, nRetries)

   Local lRet := .T.
   Local aLocks
   Local cSql
   Local cValue
   Local aAdded := {}
   Local nRet
   Local cIns
   Local cDel

   DEFAULT oCnn TO SR_GetConnection()
   DEFAULT nRetries TO 0

   IF oCnn:oSqlTransact == NIL
      Return .T.
   ENDIF

   Do Case
   Case HB_IsChar(uLocks)
      aLocks := {uLocks}
   Case HB_IsArray(uLocks)
      aLocks := uLocks
   Otherwise
      aLocks := {SR_Val2Char(uLocks)}
   EndCase

   For Each cValue In aLocks

      cValue := SR_Val2Char(cValue)

      cIns := "INSERT INTO " + SR_GetToolsOwner() + ;
         "SR_MGMNTLOCKS ( LOCK_, WSID_, SPID_ ) VALUES ( '" + cValue + "', '" + SR_GetInternalID() + ;
         "', (select pg_backend_pid()) )"
      cDel := "DELETE FROM " + SR_GetToolsOwner() + ;
         "SR_MGMNTLOCKS WHERE SPID_ NOT IN (select pg_stat_get_backend_pid(pg_stat_get_backend_idset()))"

      nRet := oCnn:oSqlTransact:Exec(cIns, .F.)
      oCnn:oSqlTransact:Commit()

      IF nRet != SQL_SUCCESS .AND. nRet != SQL_SUCCESS_WITH_INFO
         oCnn:oSqlTransact:Exec(cDel, .F.)
         oCnn:oSqlTransact:Commit()
         nRet := oCnn:oSqlTransact:Exec(cIns, .F.)
         oCnn:oSqlTransact:Commit()

         IF nRet != SQL_SUCCESS .AND. nRet != SQL_SUCCESS_WITH_INFO
            Do While nRetries > 0
               oCnn:oSqlTransact:Exec(cDel, .F.)
               oCnn:oSqlTransact:Commit()
               nRet := oCnn:oSqlTransact:Exec(cIns, .F.)
               oCnn:oSqlTransact:Commit()

               IF nRet != SQL_SUCCESS .AND. nRet != SQL_SUCCESS_WITH_INFO
                  Inkey(.5)
                  nRetries--
               ELSE
                  Exit
               ENDIF
            EndDo
         ENDIF
      ENDIF

      IF nRet == SQL_SUCCESS .OR. nRet == SQL_SUCCESS_WITH_INFO
         AAdd(aAdded, cValue)
      ELSE
         lRet := .F.
         Exit
      ENDIF
   Next

   IF !lRet
      For Each cValue In aAdded
         cSql := "DELETE FROM " + SR_GetToolsOwner() + ;
            "SR_MGMNTLOCKS WHERE LOCK_ = '" + cValue + "' AND WSID_ = '" + SR_GetInternalID() + "'"
         oCnn:oSqlTransact:Exec(cSql, .F.)
         oCnn:oSqlTransact:Commit()
      Next
   ENDIF

Return lRet

//----------------------------------------------------------------------------//

FUNCTION SR_ReleaseLocks(uLocks, oCnn)

   Local lRet := .T.
   Local aLocks
   Local cValue
   Local cSql

   DEFAULT oCnn TO SR_GetConnection()

   IF oCnn:oSqlTransact == NIL
      Return .F.
   ENDIF

   Do Case
   Case HB_IsChar(uLocks)
      aLocks := {uLocks}
   Case HB_IsArray(uLocks)
      aLocks := uLocks
   Otherwise
      aLocks := {SR_Val2Char(uLocks)}
   EndCase

   For Each cValue In aLocks
      cValue := SR_Val2Char(cValue)
      cSql := "DELETE FROM " + SR_GetToolsOwner() + ;
         "SR_MGMNTLOCKS WHERE LOCK_ = '" + cValue + "' AND WSID_ = '" + SR_GetInternalID() + "'"

      oCnn:oSqlTransact:Exec(cSql, .T.)
      oCnn:oSqlTransact:Commit()
   Next

Return lRet

//----------------------------------------------------------------------------//

FUNCTION SR_ListLocks(oCnn, lAll)

   Local aLocks := {}

   DEFAULT oCnn TO SR_GetConnection()
   DEFAULT lAll TO .F.

   IF oCnn:oSqlTransact == NIL
      Return {}
   ENDIF

   // Housekeeping to avoid wrong info

   oCnn:oSqlTransact:Exec("DELETE FROM  " + SR_GetToolsOwner() + ;
      "SR_MGMNTLOCKS WHERE SPID_ NOT IN (select pg_stat_get_backend_pid(pg_stat_get_backend_idset()))", .F.)
   oCnn:oSqlTransact:Commit()
   oCnn:oSqlTransact:Exec("SELECT LOCK_, WSID_, SPID_ FROM " + SR_GetToolsOwner() + ;
      "SR_MGMNTLOCKS" + IIf(lAll, " WHERE WSID_ = '" + SR_GetInternalID() + "'", ""), .F., .T., @aLocks)

Return aLocks

//----------------------------------------------------------------------------//

#if 0
FUNCTION DetectDBFromDSN(cConnect) // deprecated

Return SR_DetectDBFromDSN(cConnect)
#endif

//----------------------------------------------------------------------------//

FUNCTION SR_DetectDBFromDSN(cConnect)

   Local aItem
   Local cBuff
   Local aToken
   Local aCon := hb_atokens(cConnect,";")

   For Each aItem In aCon
      aToken := hb_atokens(aItem,"=")
      cBuff := Upper(aToken[1])
#ifdef __XHARBOUR__
      Do Case
      //CASE cBuff == "OCI"
      //   Return CONNECT_ORACLE
      //CASE cBuff == "OCI2"
      //   Return CONNECT_ORACLE2
      Case cBuff == "PGS"
         Return CONNECT_POSTGRES
      //CASE cBuff == "MYSQL"
      //   Return CONNECT_MYSQL
      //CASE cBuff == "MARIA"
      //   //Return CONNECT_MARIA (deprecated)
      //   Return CONNECT_MARIADB
      //CASE cBuff == "MARIADB"
      //   Return CONNECT_MARIADB
      //CASE cBuff == "FB" .OR. ;
      //     cBuff == "FIREBIRD" .OR. ;
      //     cBuff == "IB"
      //   Return CONNECT_FIREBIRD
      //CASE cBuff == "FB3" .OR. ;
      //     cBuff == "FIREBIRD3"
      //   Return CONNECT_FIREBIRD3
      //CASE cBuff == "FB4" .OR. ;
      //     cBuff == "FIREBIRD4"
      //   Return CONNECT_FIREBIRD4
      //CASE cBuff == "FB5" .OR. ;
      //     cBuff == "FIREBIRD5"
      //   Return CONNECT_FIREBIRD5
      Case cBuff == "DSN" .OR. ;
           cBuff == "DRIVER"
         Return CONNECT_ODBC
      EndCase
#else
      Switch cBuff
      //CASE "OCI"
      //   Return CONNECT_ORACLE
      //CASE "OCI2"
      //   Return CONNECT_ORACLE2
      Case "PGS"
         Return CONNECT_POSTGRES
      //CASE "MYSQL"
      //   Return CONNECT_MYSQL
      //CASE "MARIA"
      //CASE "MARIADB"
      //   //Return CONNECT_MARIA (deprecated)
      //   Return CONNECT_MARIADB
      //CASE "FB"
      //CASE "FIREBIRD"
      //CASE "IB"
      //   Return CONNECT_FIREBIRD
      //CASE "FB3"
      //CASE "FIREBIRD3"
      //   Return CONNECT_FIREBIRD3
      //CASE "FB4"
      //CASE "FIREBIRD4"
      //   Return CONNECT_FIREBIRD4
      //CASE "FB5"
      //CASE "FIREBIRD5"
      //   Return CONNECT_FIREBIRD5
      Case "DSN"
      Case "DRIVER"
         Return CONNECT_ODBC
      EndSwitch
#endif
   Next

Return SQLRDD_RDBMS_UNKNOW

//----------------------------------------------------------------------------//

#pragma BEGINDUMP

#include "compat.h"

static HB_BOOL s_fMultiLang = HB_FALSE;
static HB_BOOL s_fShutDown = HB_FALSE;
static HB_BOOL s_fGoTopOnScope = HB_TRUE;
static HB_BOOL s_fSerializedAsString = HB_FALSE;
static HB_BOOL s_fHideRecno = HB_TRUE;
static HB_BOOL s_fHideHistoric = HB_FALSE;
static HB_BOOL s_fUseDeleteds = HB_TRUE;
// Culik added new global to tell if we will serialize arrays as json or xml
static HB_BOOL s_fSerializeArrayAsJson = HB_FALSE;
// Culik added new global to tell if we are using sqlverser 2008 or newer
static HB_BOOL s_fSql2008newTypes = HB_FALSE;

static HB_BOOL s_iOldPgsBehavior = HB_FALSE;
static HB_BOOL s_fShortasNum = HB_FALSE;

HB_BOOL HB_EXPORT sr_isMultilang(void)
{
  return s_fMultiLang;
}

HB_FUNC(SR_SETMULTILANG)
{
  hb_retl(s_fMultiLang);
  if (HB_ISLOG(1)) {
    s_fMultiLang = hb_parl(1);
  }
}

HB_BOOL HB_EXPORT sr_isShutdownProcess(void)
{
  return s_fShutDown;
}

HB_FUNC(SR_SETSHUTDOWN)
{
  hb_retl(s_fShutDown);
  if (HB_ISLOG(1)) {
    s_fShutDown = hb_parl(1);
  }
}

HB_BOOL HB_EXPORT sr_GoTopOnScope(void)
{
  return s_fGoTopOnScope;
}

HB_FUNC(SR_SETGOTOPONSCOPE)
{
  hb_retl(s_fGoTopOnScope);
  if (HB_ISLOG(1)) {
    s_fGoTopOnScope = hb_parl(1);
  }
}

HB_BOOL HB_EXPORT sr_lSerializedAsString(void)
{
  return s_fSerializedAsString;
}

HB_FUNC(SR_SETSERIALIZEDSTRING)
{
  hb_retl(s_fSerializedAsString);
  if (HB_ISLOG(1)) {
    s_fSerializedAsString = hb_parl(1);
  }
}

HB_BOOL HB_EXPORT sr_lHideRecno(void)
{
  return s_fHideRecno;
}

HB_FUNC(SR_SETHIDERECNO)
{
  hb_retl(s_fHideRecno);
  if (HB_ISLOG(1)) {
    s_fHideRecno = hb_parl(1);
  }
}

HB_BOOL HB_EXPORT sr_lHideHistoric(void)
{
  return s_fHideHistoric;
}

HB_FUNC(SR_SETHIDEHISTORIC)
{
  hb_retl(s_fHideHistoric);
  if (HB_ISLOG(1)) {
    s_fHideHistoric = hb_parl(1);
  }
}

HB_BOOL HB_EXPORT sr_UseDeleteds(void)
{
  return s_fUseDeleteds;
}

HB_FUNC(SR_USEDELETEDS)
{
  hb_retl(s_fUseDeleteds);
  if (HB_ISLOG(1)) {
    s_fUseDeleteds = hb_parl(1);
  }
}

HB_BOOL HB_EXPORT sr_lSerializeArrayAsJson(void)
{
  return s_fSerializeArrayAsJson;
}

HB_FUNC(SR_SETSERIALIZEARRAYASJSON)
{
  hb_retl(s_fSerializeArrayAsJson);
  if (HB_ISLOG(1)) {
    s_fSerializeArrayAsJson = hb_parl(1);
  }
}

HB_BOOL HB_EXPORT sr_lsql2008newTypes(void)
{
  return s_fSql2008newTypes;
}

HB_BOOL HB_EXPORT sr_iOldPgsBehavior(void)
{
  return s_iOldPgsBehavior;
}

HB_FUNC(SR_GETSQL2008NEWTYPES)
{
  hb_retl(s_fSql2008newTypes);
}

HB_FUNC(SR_SETSQL2008NEWTYPES)
{
  hb_retl(s_fSql2008newTypes);
  if (HB_ISLOG(1)) {
    s_fSql2008newTypes = hb_parl(1);
  }
}

HB_FUNC(SR_SETPGSOLDBEHAVIOR)
{
  int32_t iOld = s_iOldPgsBehavior;
  if (HB_ISLOG(1)) {
    s_iOldPgsBehavior = hb_parl(1);
  }
  hb_retl(iOld);
}


HB_BOOL HB_EXPORT sr_fShortasNum(void)
{
  return s_fShortasNum;
}

HB_FUNC(SR_SETFIREBIRDUSESHORTASNUM)
{
  int32_t iOld = s_fShortasNum;
  if (HB_ISLOG(1)) {
    s_fShortasNum = hb_parl(1);
  }
  hb_retl(iOld);
}

#pragma ENDDUMP

//----------------------------------------------------------------------------//

FUNCTION SR_Version()

Return HB_SR__VERSION_STRING + ", Build " + AllTrim(StrZero(HB_SQLRDD_BUILD, 4)) + ", " + HB_SR__MGMNT_VERSION

//----------------------------------------------------------------------------//

Exit Procedure SQLRDD_ShutDown()

   sr_setShutDown(.T.)

Return

//----------------------------------------------------------------------------//
