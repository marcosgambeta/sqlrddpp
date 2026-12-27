// Main Connection Class
// Copyright (c) 2003 - Marcelo Lombardo  <lombardo@uol.com.br>

// This class does not work alone. It should be superclass of
// database-specific connection class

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

#include <hbclass.ch>
#include <common.ch>
#include <error.ch>

#include "sqlodbc.ch"
#include "sqlrdd.ch"
#include "sqlrddpp.ch"
#include "msg.ch"
#include "sqlrddsetup.ch"

#define DEBUGSESSION     .F.

// set of macros to check the RDBMS
#define ISACCESS() (::nSystemID == SQLRDD_RDBMS_ACCESS)
#define ISADABAS() (::nSystemID == SQLRDD_RDBMS_ADABAS)
#define ISAZURE() (::nSystemID == SQLRDD_RDBMS_AZURE)
#define ISCACHE() (::nSystemID == SQLRDD_RDBMS_CACHE)
#define ISCUBRID() (::nsystemID == SQLRDD_RDBMS_CUBRID)
#define ISFIREBIRD() (::nSystemID == SQLRDD_RDBMS_FIREBR)
#define ISFIREBIRD3() (::nSystemID == SQLRDD_RDBMS_FIREBR3)
#define ISFIREBIRD4() (::nSystemID == SQLRDD_RDBMS_FIREBR4)
#define ISFIREBIRD5() (::nSystemID == SQLRDD_RDBMS_FIREBR5)
#define ISIBMDB2() (::nSystemID == SQLRDD_RDBMS_IBMDB2)
#define ISINFORM() (::nSystemID == SQLRDD_RDBMS_INFORM)
#define ISINGRES() (::nSystemID == SQLRDD_RDBMS_INGRES)
#define ISMARIADB() (::nSystemID == SQLRDD_RDBMS_MARIADB)
#define ISMSSQL6() (::nSystemID == SQLRDD_RDBMS_MSSQL6)
#define ISMSSQL7() (::nSystemID == SQLRDD_RDBMS_MSSQL7)
#define ISMYSQL() (::nSystemID == SQLRDD_RDBMS_MYSQL)
#define ISORACLE() (::nSystemID == SQLRDD_RDBMS_ORACLE)
#define ISPOSTGRESQL() (::nsystemID == SQLRDD_RDBMS_POSTGR)
#define ISSQLANY() (::nSystemID == SQLRDD_RDBMS_SQLANY)
#define ISSQLBAS() (::nSystemID == SQLRDD_RDBMS_SQLBAS)
#define ISSYBASE() (::nSystemID == SQLRDD_RDBMS_SYBASE)

Static s_lNwgOldCompat := .F.

//----------------------------------------------------------------------------//

CLASS SR_CONNECTION

   CLASSDATA lFreezed AS LOGICAL INIT .F.
   DATA cLowLevLogFile AS CHARACTER INIT "sqltrace.log"

   DATA nConnectionType
   DATA nSizeMaxBuff
   DATA nPreFetch
   DATA cOwner
   DATA cQueryOwner
   DATA lTrace
   DATA oSqlTransact
   DATA oCache
   DATA nSelMeth
   DATA nEmptyMode
   DATA nDateMode
   DATA oSql
   DATA cNextQuery
   DATA sSiteName
   DATA cSQLError
   DATA cResult
   DATA uSid
   DATA cLockWait

   DATA cTargetDB, cSystemName, nSystemID, cSystemVers READONLY
   DATA nFields, aFields, hEnv, hDbc, /*nRetCode,*/ nVersion READONLY
   DATA nRetCode
   // CULIK 18/10/2010 Adicionado para indicar se o indice contem cluster
   DATA lClustered AS LOGICAL INIT .F. READONLY
   //culik 30/12/2011 adicionado para indicar se e  sqlserver versao 2008 ou superior
   DATA lSqlServer2008 AS LOGICAL INIT .F.
   DATA lPostgresql8   AS LOGICAL INIT .F. // do we have postgressql >= 8.3
   DATA lPostgresql83  AS LOGICAL INIT .F. // do we have postgressql >= 8.3
   DATA lMariaDb       AS LOGICAL INIT .F. // do we have mariadb
   DATA oHashActiveWAs

   DATA aTableInfo INIT {=>}
   DATA aFieldModifier

   DATA cDsnTblData
   DATA cDsnTblIndx
   DATA cDsnTblLob

   DATA lNative         AS LOGICAL INIT .T.
   DATA lComments       AS LOGICAL INIT .T.
   DATA lQueryOnly      AS LOGICAL INIT .F.
   DATA lLowLevSqlDbg   AS LOGICAL INIT .F.
   DATA lAutoCommit     AS LOGICAL INIT .F.
   DATA lUseRepl        AS LOGICAL INIT .F.
   DATA lCounter        AS LOGICAL INIT .F.
   DATA lLogDateTime    AS LOGICAL INIT .F.
   DATA lCluster        AS LOGICAL INIT .F.
   DATA lCompress       AS LOGICAL INIT .F. // to enable mysql compression

//   DATA nParallel
//   DATA cLastLine
//   DATA lWantCommit AS LOGICAL INIT .F.
//   DATA lLocks      AS LOGICAL INIT .F.
//   DATA SimulateLL  AS LOGICAL INIT .F.
//   DATA cTempDir         AS CHARACTER   INIT ""

   DATA lSetNext         AS LOGICAL    INIT .F.
   DATA lResultSet       AS LOGICAL    INIT .T.
   DATA lAllInCache      AS LOGICAL    INIT .F. // Handles whether derived workareas are ALL_IN_CACHE or not
   DATA cLastComm        AS CHARACTER  INIT ""
   DATA cMgmntVers       AS CHARACTER  INIT ""
   DATA cLoginTime       AS CHARACTER  INIT ""
   DATA cAppUser         AS CHARACTER  INIT ""
   DATA cSite            AS CHARACTER  INIT ""
   DATA lHistEnable      AS LOGICAL    INIT .T.
   DATA lTraceToDBF      AS LOGICAL    INIT .F.
   DATA lTraceToScreen   AS LOGICAL    INIT .F.
   DATA nTimeTraceMin    AS NUMERIC    INIT 1000
   DATA nLogMode         AS NUMERIC    INIT SQLLOGCHANGES_NOLOG
   DATA hStmt            //AS NUMERIC    INIT 0
   DATA nConnID          AS NUMERIC    INIT 0
   DATA nID              AS NUMERIC    INIT 0
   DATA nTransacCount    AS NUMERIC    INIT 0
   DATA nMaxTextLines    AS NUMERIC    INIT 100
   DATA nLockWaitTime    AS NUMERIC    INIT 1
   DATA lShowTxtMemo     AS LOGICAL    INIT .F.
   DATA nIteractions     AS NUMERIC    INIT 0
   DATA nAutoCommit      AS NUMERIC    INIT 0
   DATA lUseSequences    AS LOGICAL    INIT .T.
   DATA nTCCompat        AS NUMERIC    INIT 0      // TopConnect compatibility mode

   DATA cTempFile
   DATA oODBCTemp
   DATA oOdbc
   DATA nSetOpt
   DATA nSetValue
   DATA nMiliseconds
   DATA cPort, cHost, oSock, cDBS, cDrv, cDTB, cHandle       // RPC stuff
   DATA cCharSet
   DATA cNetLibrary
   DATA cApp
   // Culik Added to tell to postgresql use ssl
   DATA sslcert
   DATA sslkey
   DATA sslrootcert
   DATA sslcrl
   // CULIK 21/3/2011 Adicionado para indicar se o indice contem cluster
   // DATA lClustered AS LOGICAL INIT .F. READONLY (disabled/duplicated)
   //culik 30/12/2011 adicionado para indicar se e  sqlserver versao 2008 ou superior
   // DATA lSqlServer2008 AS LOGICAL INIT .F. (disabled/duplicated)
   DATA lOracle12      AS LOGICAL INIT .F. // do we have Oracle >= 12.0

   DATA lBind INIT .F.
   DATA cSqlPrepare INIT ""
   DATA aBindParameters INIT {}

   PROTECTED:

   DATA cConnect
   DATA cDSN
   DATA cUser
   DATA cPassword

   EXPORTED:

   METHOD Connect(cDSN, cUser, cPassword, nVersion, cOwner, nSizeMaxBuff, lTrace, cConnect, nPrefetch, cTargetDB, nSelMeth, nEmptyMode, nDateMode, lCounter, lAutoCommit, nTimeout) CONSTRUCTOR
   METHOD ConnectRaw(cDSN, cUser, cPassword, nVersion, cOwner, nSizeMaxBuff, lTrace, cConnect, nPrefetch, cTargetDB, nSelMeth, nEmptyMode, nDateMode, lCounter, lAutoCommit, nTimeout) VIRTUAL
   METHOD DetectTargetDb()
   METHOD RPCTalk(cSend)
   METHOD End()
   METHOD GetInfo(nType)
   METHOD SetOptions(nType, uBuffer)
   METHOD GetOptions(nType)
   METHOD LastError()
   METHOD Commit(lNoLog)
   METHOD RollBack()
   METHOD IniFields(lReSelect, cTable, cCommand, lLoadCache, cWhere, cRecnoName, cDeletedName, lRefCursor) VIRTUAL
   METHOD ExecuteRaw() VIRTUAL
   METHOD Execute(cCommand, lErrMsg, nLogMode, cType, lNeverLog)
   METHOD Exec(cCommand, lMsg, lFetch, aArray, cFile, cAlias, nMaxRecords, lNoRecno, cRecnoName, cDeletedName, lTranslate, nLogMode, cType)
   METHOD AllocStatement()
   METHOD SetStmtOptions(nType, uBuffer)
   METHOD RuntimeErr(cOperation, cErr)
   METHOD FreeStatement() VIRTUAL
   METHOD Fetch(aLine, lTranslate, aFields)
   METHOD FetchRaw(lTranslate, aFields) VIRTUAL
   METHOD FieldGet(nField, aField, lTranslate) VIRTUAL
   METHOD SetNextOpt(nSet, nOpt)
   METHOD MoreResults() VIRTUAL
   METHOD Getline(aFields, lTranslate, aArray)
   METHOD GetStruct(cTable)
   METHOD WriteMemo(hDbc, cFileName, nRecno, cRecnoName, aColumnsAndData) VIRTUAL
   METHOD ListCatTables(cOwner)
   METHOD DriverCatTables() VIRTUAL
   METHOD FetchMultiple(lTranslate, aFields, aCache, nCurrentFetch, aInfo, nDirection, hnRecno, lFetchAll, aFetch, uRecord, nPos) VIRTUAL
   METHOD LogQuery(cCommand, cType, nLogMode, nCost) //METHOD LogQuery(cSql, cType)

   METHOD SQLType(nType, cName, nLen)
   METHOD SQLLen(nType, nLen, nDec)

   METHOD GetConnectionID() INLINE (::uSid)
   METHOD KillConnectionID(nID) VIRTUAL
   METHOD ExecSPRC(cComm, lMsg, lFetch, aArray, cFile, cAlias, cVar, nMaxRecords, lNoRecno, cRecnoName, cDeletedName, lTranslate, nLogMode) VIRTUAL
   METHOD ExecSP(cComm, aReturn, nParam) VIRTUAL
   METHOD GetAffectedRows() Virtual

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:LogQuery(cCommand, cType, nLogMode, nCost)

   Local cSql
   Local cMode
   Local oSql
   Local cStack

   DEFAULT cType TO SQLLOGCHANGES_TYPE_DML
   DEFAULT nLogMode TO ::nLogMode
   DEFAULT nCost TO 0

   cMode := StrZero(nLogMode, SQLLOGCHANGES_SIZE)

   IF ::cQueryOwner == NIL
      IF !Empty(SR_GetGlobalOwner())
         ::cQueryOwner := AllTrim(SR_GetGlobalOwner())
      ELSEIF !Empty(::oSql:cOwner)
         ::cQueryOwner := AllTrim(::cOwner)
      ENDIF

      IF (!Empty(::cQueryOwner)) .AND. Right(::cQueryOwner, 1) != "."
         ::cQueryOwner += "."
      ENDIF

      IF Empty(::cQueryOwner)
         ::cQueryOwner := ""
      ENDIF

   ENDIF

   IF SubStr(cMode, 4, 1) == "1" .OR. ::oSqlTransact == NIL
      oSql := SELF
   ELSE
      oSql := ::oSqlTransact
   ENDIF

   IF SubStr(cMode, 1, 1) == "1"
      cStack := sr_cDbValue(SR_GetStack(), ::nSystemID)
   ELSE
      cStack := " NULL"
   ENDIF

   cSql := "INSERT INTO " + ::cQueryOwner + "SR_MGMNTLOGCHG (SPID_, WPID_, TYPE_, APPUSER_, TIME_, QUERY_, CALLSTACK_, SITE_, CONTROL_, COST_ ) VALUES ( " + ;
           Str(::uSid) + "," + Str(SR_GetCurrInstanceID()) + ", '" + cType + "','" + ::cAppUser + "','" + DToS(Date()) + Time() + StrZero(Seconds() * 1000, 8) + "'," + sr_cDbValue(cCommand, ::nSystemID) + "," + cStack + ",'" + ::cSite + "', NULL, " + Str(nCost) + " )"
   oSql:execute(cSql, , , .T.)
   oSql:FreeStatement()

   IF SubStr(cMode, 4, 1) != "1"
      oSql:Commit()
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:ListCatTables(cOwner)

   Local aRet := {}
   Local aRet2 //:= {} (value not used)
   Local i

   //HB_SYMBOL_UNUSED(aRet2)

   DEFAULT cOwner TO SR_SetGlobalOwner()

   IF Right(cOwner, 1) == "."
      cOwner := SubStr(cOwner, 1, Len(cOwner) - 1)
   ENDIF

   Switch ::nSystemID
   Case SQLRDD_RDBMS_MSSQL7
   Case SQLRDD_RDBMS_SYBASE
      IF Empty(cOwner)
         ::Exec("select name from sysobjects where type = N'U' order by name", .T., .T., @aRet)
      ELSE
         ::Exec("select name from sysobjects where type = N'U' and user_name(uid) = '" + cOwner + "' order by name", .T., .T., @aRet)
      ENDIF
      Exit
   Case SQLRDD_RDBMS_POSTGR
      IF Empty(cOwner)
         ::Exec("select tablename from pg_tables where schemaname = 'public' order by tablename", .T., .T., @aRet)
      ELSE
         ::Exec("select tablename from pg_tables where schemaname = '" + cOwner + "' order by tablename", .T., .T., @aRet)
      ENDIF
      Exit
   Case SQLRDD_RDBMS_ORACLE
      IF Empty(cOwner)
         ::Exec("select table_name from user_tables order by TABLE_NAME", .T., .T., @aRet)
      ELSE
         ::Exec("select TABLE_NAME from all_tables where owner = '" + cOwner + "' order by TABLE_NAME", .T., .T., @aRet)
      ENDIF
      Exit
   Case SQLRDD_RDBMS_MYSQL
   Case SQLRDD_RDBMS_MARIADB
      ::Exec("show tables", .T., .T., @aRet)
      Exit
   Case SQLRDD_RDBMS_ADABAS
   Case SQLRDD_RDBMS_IBMDB2
   Case SQLRDD_RDBMS_CACHE
   Case SQLRDD_RDBMS_INGRES
      aRet := ::DriverCatTables()
      Exit
   Case SQLRDD_RDBMS_FIREBR
   Case SQLRDD_RDBMS_FIREBR3
   Case SQLRDD_RDBMS_FIREBR4
   Case SQLRDD_RDBMS_FIREBR5
      IF Empty(cOwner)
         ::Exec("select RDB$RELATION_NAME from RDB$RELATIONS where RDB$FLAGS = 1 order by RDB$RELATION_NAME", .T., .T., @aRet)
      ELSE
         ::Exec("select RDB$RELATION_NAME from RDB$RELATIONS where RDB$FLAGS = 1 AND RDB$OWNER_NAME = '" + cOwner + "' order by RDB$RELATION_NAME", .T., .T., @aRet)
      ENDIF
   EndSwitch

   aRet2 := Array(Len(aRet))
   For i := 1 To Len(aRet)
      aRet2[i] := Upper(RTrim(aRet[i, 1]))
   Next i

Return aRet2

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:Fetch(aLine, lTranslate, aFields)

   Local lResults := HB_IsArray(aLine)
   Local i
   Local nRet := ::FetchRaw(lTranslate, aFields)

   IF nRet == SQL_SUCCESS .AND. lResults
      ASize(aLine, ::nFields)
      For i := 1 To ::nFields
         aLine[i] := ::FieldGet(i, ::aFields, lTranslate)
      Next i
   ENDIF

Return nRet

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:GetStruct(cTable)
Return ::oSql:IniFields(.T., cTable, , .F.)

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:Getline(aFields, lTranslate, aArray)

   Local i

   IF aArray == NIL
      aArray := Array(Len(aFields))
   ELSEIF Len(aArray) < Len(aFields)
      ASize(aArray, Len(aFields))
   ENDIF

   For i := 1 To Len(aFields)
      aArray[i] := ::FieldGet(i, aFields, lTranslate)
   Next i

Return aArray

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:SetNextOpt(nSet, nOpt)

   ::lSetNext := .T.
   ::nSetOpt := nSet
   ::nSetValue := nOpt

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:Exec(cCommand, lMsg, lFetch, aArray, cFile, cAlias, nMaxRecords, lNoRecno, cRecnoName, cDeletedName, lTranslate, nLogMode, cType)

   Local nRet //:= 0 (value not used)
   Local i
   Local j
   Local n
   Local cEste
   Local cCampo
   Local aDb
   Local nFieldRec
   Local aFields
   //Local nBlocks (variable not used)
   Local nAllocated //:= 0 (value not used)
   Local nLenMemo
   Local nLinesMemo
   Local aMemo
   Local cFileTemp

   DEFAULT nLogMode TO ::nLogMode
   DEFAULT cType TO SQLLOGCHANGES_TYPE_DML

   IF ::lTraceToDBF
      SR_WriteDbLog(cCommand, SELF)
   ENDIF
   IF ::lTraceToScreen
      Alert(cCommand)
   ENDIF
   IF ::lLowLevSqlDbg
      SR_LogFile(::cLowLevLogFile, {cCommand}, ::lLogDateTime)
   ENDIF

   IF ::lFreezed
      Return SQL_SUCCESS
   ENDIF

   DEFAULT lMsg TO .T.
   DEFAULT lFetch TO .F.
   DEFAULT nMaxRecords TO 99999999999999
   DEFAULT lNoRecno TO .F.
   DEFAULT cRecnoName TO SR_RecnoName()
   DEFAULT cDeletedName TO SR_DeletedName()

   IF !Empty(cFile)
      HB_FNameSplit(cFile, , @cFileTemp)
      DEFAULT cAlias TO cFileTemp
   ENDIF

   IF cCommand == NIL
      Return SQL_ERROR
   ENDIF

   ::cLastComm := cCommand

   IF nLogMode > 0 .AND. StrZero(nLogMode, SQLLOGCHANGES_SIZE)[6] == "1" .AND. ((!Upper(SubStr(LTrim(cCommand), 1, 6)) $ "SELECT,") .OR. cType == SQLLOGCHANGES_TYPE_LOCK)
      ::LogQuery(cCommand, cType, nLogMode)
   ENDIF

   ::AllocStatement()
   ::nMiliseconds := Seconds() * 100
   nRet := ::ExecuteRaw(cCommand)

   IF nLogMode > 0 .AND. StrZero(nLogMode, SQLLOGCHANGES_SIZE)[5] == "1" .AND. ((!Upper(SubStr(LTrim(cCommand), 1, 6)) $ "SELECT,") .OR. cType == SQLLOGCHANGES_TYPE_LOCK)
      ::LogQuery(cCommand, cType, nLogMode)
   ENDIF

   lFetch := lFetch .AND. ::lResultSet

   IF nRet != SQL_SUCCESS .AND. nRet != SQL_SUCCESS_WITH_INFO .AND. (!(("DELETE FROM " $ Upper(cCommand) .OR. "UPDATE " $ Upper(Left(cCommand, 7))) .AND. nRet == SQL_NO_DATA_FOUND))

      ::nRetCode := nRet
      ::cSQLError := ""
      IF lMsg
         IF Len(cCommand) > 10000
            ::RunTimeErr("", "SQLExecDirect Error" + SR_CRLF + ::LastError() + SR_CRLF + ;
               "Command sent to database : " + SR_CRLF + SubStr(cCommand, 1, 2000) + ;
               " ... (command too long to display here)")
         ELSE
            ::RunTimeErr("", "SQLExecDirect Error" + SR_CRLF + ::LastError() + SR_CRLF + ;
               "Command sent to database : " + SR_CRLF + cCommand)
         ENDIF
      ELSE
         ::cSQLError := ::LastError()
      ENDIF
   ELSE

      ::nRetCode := nRet
      ::nMiliseconds := (Seconds() * 100) - ::nMiliseconds

      IF ::nMiliseconds > ::nTimeTraceMin
         SR_WriteTimeLog(cCommand, SELF, ::nMiliseconds)
      ENDIF

      IF lFetch
         IF !Empty(cFile)

            aFields := ::IniFields(.F.,,,,, cRecnoName, cDeletedName)

            IF Select(cAlias) == 0
               aDb := {}
               IF lNoRecno
                  For i := 1 To Len(aFields)
                     IF aFields[i, 1] != cRecnoName
                        AAdd(aDb, aFields[i])
                     ELSE
                        nFieldRec := i
                     ENDIF
                  Next i
                  DBCreate(cFile, SR_AdjustNum(aDb), SR_SetRDDTemp())
               ELSE
                  DBCreate(cFile, SR_AdjustNum(aFields), SR_SetRDDTemp())
               ENDIF

               DBUseArea(.T., SR_SetRDDTemp(), cFile, cAlias, .F.)
            ELSE
               DBSelectArea(cAlias)
            ENDIF

            n := 1

            Do While n <= nMaxRecords .AND. ((::nRetCode := ::Fetch(, lTranslate)) == SQL_SUCCESS)

               APPEND BLANK

               IF nFieldRec == NIL
                  For i := 1 To Len(aFields)
                     FieldPut(i, ::FieldGet(i, aFields, lTranslate))
                  Next i
               ELSE
                  For i := 1 To Len(aFields)
                     Do Case
                     Case i == nFieldRec
                        ::FieldGet(i, aFields, lTranslate)
                     Case i > nFieldRec
                        FieldPut(i - 1, ::FieldGet(i, aFields, lTranslate))
                     Case i < nFieldRec
                        FieldPut(i, ::FieldGet(i, aFields, lTranslate))
                     EndCase
                  Next i
               ENDIF

               n++

            EndDo

            DBGoTop()

         ELSEIF aArray == NIL

            ::cResult := ""
            n := 0
            aFields := ::IniFields(.F.,,,,, cRecnoName, cDeletedName)

            For i := 1 To Len(aFields)
               ::cResult += PadR(aFields[i, 1], IIf(aFields[i, 2] == "M", Max(Len(aFields[i, 1]), IIf(::lShowTxtMemo, 79, 30)), Max(Len(aFields[i, 1]), aFields[i, 3])), "-") + " "
            Next i

            ::cResult += SR_CRLF
            aMemo := Array(Len(aFields))

            Do While n <= ::nMaxTextLines .AND. ((::nRetCode := ::Fetch(, lTranslate)) == SQL_SUCCESS)

               cEste := ""
               nLenMemo := 0
               nLinesMemo := 0

               For i := 1 To Len(aFields)
                  cCampo := ::FieldGet(i, aFields, lTranslate)
                  IF aFields[i, 2] == "M"
                     nLenMemo := Max(Len(aFields[i, 1]), IIf(::lShowTxtMemo, 79, 30))
                     nLinesMemo := Max(mlCount(cCampo, nLenMemo), nLinesMemo)
                     cEste += memoline(cCampo, nLenMemo, 1) + " "
                     aMemo[i] := cCampo
                  ELSE
                     cEste += PadR(SR_Val2Char(cCampo), Max(Len(aFields[i, 1]), aFields[i, 3])) + " "
                  ENDIF
               Next i

               ::cResult += cEste + SR_CRLF
               n++

               IF ::lShowTxtMemo .AND. nLinesMemo > 1
                  For j := 2 To nLinesMemo
                     cEste := ""
                     For i := 1 To Len(aFields)
                        IF aFields[i, 2] == "M"
                           cEste += memoline(aMemo[i], nLenMemo, j) + " "
                        ELSE
                           cEste += Space(Max(Len(aFields[i, 1]), aFields[i, 3])) + " "
                        ENDIF
                     Next i
                     ::cResult += cEste + SR_CRLF
                     n++
                  Next j
               ENDIF

            EndDo

         ELSE      // Retorno deve ser para Array !

            //AsizeAlloc(aArray, 300) // TODO: ASIZEALLOC does nothing in Harbour

            IF HB_IsArray(aArray)
               IF Len(aArray) == 0
                  ASize(aArray, SR_ARRAY_BLOCK1)
                  nAllocated := SR_ARRAY_BLOCK1
               ELSE
                  nAllocated := Len(aArray)
               ENDIF
            ELSE
               aArray := Array(SR_ARRAY_BLOCK1)
               nAllocated := SR_ARRAY_BLOCK1
            ENDIF

            //nBlocks := 1 (variable and value not used)
            n := 0
            aFields := ::IniFields(.F.,,,,, cRecnoName, cDeletedName)

            Do While (::nRetCode := ::Fetch(, lTranslate)) == SQL_SUCCESS
               n++
               IF n > nAllocated
                  Switch nAllocated
                  Case SR_ARRAY_BLOCK1
                     nAllocated := SR_ARRAY_BLOCK2
                     Exit
                  Case SR_ARRAY_BLOCK2
                     nAllocated := SR_ARRAY_BLOCK3
                     Exit
                  Case SR_ARRAY_BLOCK3
                     nAllocated := SR_ARRAY_BLOCK4
                     Exit
                  Case SR_ARRAY_BLOCK4
                     nAllocated := SR_ARRAY_BLOCK5
                     Exit
                  SR_OTHERWISE
                     nAllocated += SR_ARRAY_BLOCK5
                  EndSwitch

                  ASize(aArray, nAllocated)
               ENDIF

               aArray[n] := Array(Len(aFields))
               For i := 1 To Len(aFields)
                  aArray[n, i] := ::FieldGet(i, aFields, lTranslate)
               Next i
               IF n > nMaxRecords
                  Exit
               ENDIF
            EndDo
            ASize(aArray, n)
         ENDIF
      ENDIF

      IF ::nAutoCommit > 0 .AND. Upper(SubStr(LTrim(cCommand), 1, 6)) $ "UPDATE,INSERT,DELETE"
         IF (++::nIteractions) >= ::nAutoCommit .AND. ::nTransacCount == 0
            ::Commit()
         ENDIF
      ENDIF

   ENDIF

   ::FreeStatement()

Return nRet

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:AllocStatement()
Return SQL_SUCCESS

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:Execute(cCommand, lErrMsg, nLogMode, cType, lNeverLog)

   Local nRet //:= 0 (value not used)

   //HB_SYMBOL_UNUSED(nRet)

   DEFAULT lErrMsg TO .T.
   DEFAULT lNeverLog TO .F.
   DEFAULT nLogMode TO ::nLogMode
   DEFAULT cType TO SQLLOGCHANGES_TYPE_DML

   IF ::lTraceToDBF
      SR_WriteDbLog(cCommand, SELF)
   ENDIF
   IF ::lTraceToScreen
      Alert(cCommand)
   ENDIF
   IF ::lLowLevSqlDbg
      SR_LogFile(::cLowLevLogFile, {cCommand}, ::lLogDateTime)
   ENDIF

   IF ::lFreezed
      Return 0
   ENDIF

   IF cCommand == NIL
      nRet := SQL_ERROR
   ELSE
      IF Len(cCommand) < 1
         ::nRetCode := nRet := 2
      ELSE
         ::cLastComm := cCommand

         IF nLogMode > 0 .AND. StrZero(nLogMode, SQLLOGCHANGES_SIZE)[6] == "1" .AND. ((!Upper(SubStr(LTrim(cCommand), 1, 6)) $ "SELECT,") .OR. cType == SQLLOGCHANGES_TYPE_LOCK) .AND. (!lNeverLog)
            ::LogQuery(cCommand, cType, nLogMode)
         ENDIF

         ::AllocStatement()
         ::nMiliseconds := Seconds() * 100

         nRet := ::ExecuteRaw(cCommand)
         ::nRetCode := nRet
         ::nMiliseconds := (Seconds() * 100) - ::nMiliseconds

         IF nLogMode > 0 .AND. StrZero(nLogMode, SQLLOGCHANGES_SIZE)[5] == "1" .AND. ((!Upper(SubStr(LTrim(cCommand), 1, 6)) $ "SELECT,") .OR. cType == SQLLOGCHANGES_TYPE_LOCK) .AND. (!lNeverLog)
            ::LogQuery(cCommand, cType, nLogMode, ::nMiliseconds)
         ENDIF

         IF ::nMiliseconds > ::nTimeTraceMin
            SR_WriteTimeLog(cCommand, SELF, ::nMiliseconds)
         ENDIF

         IF lErrMsg .AND. nRet != SQL_SUCCESS .AND. nRet != SQL_SUCCESS_WITH_INFO .AND. (!(("DELETE FROM " $ Upper(cCommand) .OR. "UPDATE " $ Upper(Left(cCommand, 7))) .AND. nRet == SQL_NO_DATA_FOUND))
            ::RunTimeErr("", "SQLExecDirect Error" + SR_CRLF + ::LastError() + SR_CRLF + ;
               "Command : " + cCommand + SR_CRLF + "hStmt   : " + SR_Val2Char(::hStmt))
         ENDIF

         IF ::nAutoCommit > 0 .AND. Upper(SubStr(LTrim(cCommand), 1, 6)) $ "UPDATE,INSERT,DELETE"
            IF (++::nIteractions) >= ::nAutoCommit .AND. ::nTransacCount == 0
               ::Commit()
            ENDIF
         ENDIF

      ENDIF
   ENDIF

Return nRet

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:LastError()
Return ""

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:RPCTalk(cSend)

   HB_SYMBOL_UNUSED(cSend)

Return ""

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:DetectTargetDb()

   Local cTargetDB := Upper(::cSystemName)
   Local aVers

   ::nSystemID := SQLRDD_RDBMS_UNKNOW

   Do Case
   Case "ORACLE" $ cTargetDB
      ::nSystemID := SQLRDD_RDBMS_ORACLE
   Case ("MICROSOFT" $ cTargetDB .AND. "SQL" $ cTargetDB .AND. "SERVER" $ cTargetDB .AND.("10.25" $ ::cSystemVers))
      ::nSystemID := SQLRDD_RDBMS_AZURE
   Case "MICROSOFT" $ cTargetDB .AND. "SQL" $ cTargetDB .AND. "SERVER" $ cTargetDB .AND. "6.5" $ ::cSystemVers
      ::nSystemID := SQLRDD_RDBMS_MSSQL6
   Case ("SQL Server" $ cTargetDB .AND. "00.53.0000" $ ::cSystemVers) .OR. ("MICROSOFT SQL SERVER" $ cTargetDB)
      ::nSystemID := SQLRDD_RDBMS_MSSQL7
      aVers := hb_atokens(::cSystemVers, '.')
      IF Val(aVers[1]) >= 8
         ::lClustered := .T.
      ENDIF
         //culik 30/12/2011 adicionado para indicar se e  sqlserver versao 2008 ou superior
      IF Val(aVers[1]) >= 10
         ::lSqlServer2008 := .T.
      ENDIF

   Case ("MICROSOFT" $ cTargetDB .AND. "SQL" $ cTargetDB .AND. "SERVER" $ cTargetDB .AND.("7.0" $ ::cSystemVers .OR. "8.0" $ ::cSystemVers .OR. "9.0" $ ::cSystemVers .OR. "10.00" $ ::cSystemVers .OR. "10.50" $ ::cSystemVers .OR. "11.00" $ ::cSystemVers)) //.OR. ( "SQL SERVER" $ cTargetDB .AND. !("SYBASE" $ cTargetDB))
      ::nSystemID := SQLRDD_RDBMS_MSSQL7
      aVers := hb_atokens(::cSystemVers, '.')
      IF Val(aVers[1]) >= 8
         ::lClustered := .T.
      ENDIF
   Case "ANYWHERE" $ cTargetDB
      ::nSystemID := SQLRDD_RDBMS_SQLANY
   Case "SYBASE" $ cTargetDB .OR. "SQL SERVER" $ cTargetDB
      ::nSystemID := SQLRDD_RDBMS_SYBASE
   Case "ACCESS" $ cTargetDB
      ::nSystemID := SQLRDD_RDBMS_ACCESS
   Case "INGRES" $ cTargetDB
      ::nSystemID := SQLRDD_RDBMS_INGRES
   Case "SQLBASE" $ cTargetDB
      ::nSystemID := SQLRDD_RDBMS_SQLBAS
   Case "INFORMIX" $ cTargetDB
      ::nSystemID := SQLRDD_RDBMS_INFORM
   Case "ADABAS" $ cTargetDB
      ::nSystemID := SQLRDD_RDBMS_ADABAS
      ::lComments := .F.
   Case "POSTGRESQL" $ cTargetDB
      ::nSystemID := SQLRDD_RDBMS_POSTGR
   Case "DB2" $ cTargetDB .OR. "SQLDS/VM" $ cTargetDB
      ::nSystemID := SQLRDD_RDBMS_IBMDB2
      ::lComments := .F.
      IF "05.03" $ ::cSystemVers       // Detects AS/400 from Win98 ODBC
         ::cSystemName := "DB2/400"
         cTargetDB := "DB2/400"
      ENDIF
   Case "MYSQL" $ cTargetDB .AND. SubStr(AllTrim(::cSystemVers), 1, 3) >= "4.1"
      ::nSystemID := SQLRDD_RDBMS_MYSQL
   Case "MARIADB" $ cTargetDB
      ::nSystemID := SQLRDD_RDBMS_MARIADB
   Case "FIREBIRD" $ cTargetDb .OR. "INTERBASE" $ cTargetdb
      ::nSystemID := SQLRDD_RDBMS_FIREBR
      aVers := hb_atokens(::cSystemVers, '.')
      IF Val(aVers[1]) >= 5
         ::nSystemID := SQLRDD_RDBMS_FIREBR5
      ELSEIF Val(aVers[1]) >= 4
         ::nSystemID := SQLRDD_RDBMS_FIREBR4
      ELSEIF Val(aVers[1]) >= 3
         ::nSystemID := SQLRDD_RDBMS_FIREBR3
      ENDIF
   Case "INTERSYSTEMS CACHE" $ cTargetDb
      ::nSystemID := SQLRDD_RDBMS_CACHE
      ::lComments := .F.
   Case "OTERRO" $ cTargetDb
      ::nSystemID := SQLRDD_RDBMS_OTERRO
      ::lComments := .F.
   Case "PERVASIVE.SQL" $ cTargetDb
      ::nSystemID := SQLRDD_RDBMS_PERVASIVE
      ::lComments := .F.
   Case "CUBRID" $ cTargetDB
      ::nSystemID := SQLRDD_RDBMS_CUBRID
   Otherwise
      IF !::lQueryOnly
         ::RuntimeErr(, SR_Msg(22) + cTargetDB + " " + ::cSystemVers)
      ENDIF
      ::lComments := .F.
   EndCase

   ::cTargetDB := cTargetDB

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:End()

   ::hEnv := NIL
   ::hDbc := NIL

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:GetInfo(nType)

   HB_SYMBOL_UNUSED(nType)

Return ""

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:GetOptions(nType)

   HB_SYMBOL_UNUSED(nType)

Return ""

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:SetOptions(nType, uBuffer)

   HB_SYMBOL_UNUSED(nType)
   HB_SYMBOL_UNUSED(uBuffer)

Return SQL_SUCCESS

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:SetStmtOptions(nType, uBuffer)

   HB_SYMBOL_UNUSED(nType)
   HB_SYMBOL_UNUSED(uBuffer)

Return SQL_SUCCESS

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:Commit(lNoLog)

   DEFAULT lNoLog TO .F.

   IF ::lTraceToDBF
      SR_WriteDbLog("COMMIT", SELF)
   ENDIF
   IF ::lTraceToScreen
      Alert("COMMIT")
   ENDIF
   IF ::lLowLevSqlDbg
      SR_LogFile(::cLowLevLogFile, {"COMMIT"}, ::lLogDateTime)
   ENDIF

   ::nIteractions := 0

   IF ::nLogMode > 0 .AND. StrZero(::nLogMode, SQLLOGCHANGES_SIZE)[2] == "1" .AND. (!lNoLog)
      IF ::cQueryOwner == NIL
         IF !Empty(SR_GetGlobalOwner())
            ::cQueryOwner := AllTrim(SR_GetGlobalOwner())
         ELSEIF !Empty(::oSql:cOwner)
            ::cQueryOwner := AllTrim(::cOwner)
         ENDIF
         IF (!Empty(::cQueryOwner)) .AND. Right(::cQueryOwner, 1) != "."
            ::cQueryOwner += "."
         ENDIF
         IF Empty(::cQueryOwner)
            ::cQueryOwner := ""
         ENDIF
      ENDIF

      IF StrZero(::nLogMode, SQLLOGCHANGES_SIZE)[4] == "1" .OR. ::oSqlTransact == NIL
         SELF:execute("DELETE FROM " + ::cQueryOwner + "SR_MGMNTLOGCHG WHERE SPID_ = " + Str(::uSid),,,, .T.)
      ELSE
         ::oSqlTransact:execute("DELETE FROM " + ::cQueryOwner + "SR_MGMNTLOGCHG WHERE SPID_ = " + Str(::uSid),,,, .T.)
         ::oSqlTransact:FreeStatement()
         ::oSqlTransact:Commit(.T.)
      ENDIF
   ENDIF

Return SQL_SUCCESS

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:RollBack()

   IF ::lTraceToDBF
      SR_WriteDbLog("ROLLBACK", SELF)
   ENDIF
   IF ::lTraceToScreen
      Alert("ROLLBACK")
   ENDIF
   IF ::lLowLevSqlDbg
      SR_LogFile(::cLowLevLogFile, {"ROLLBACK"}, ::lLogDateTime)
   ENDIF

   ::nIteractions := 0

   IF ::nLogMode > 0 .AND. StrZero(::nLogMode, SQLLOGCHANGES_SIZE)[2] == "1"
      IF ::cQueryOwner == NIL
         IF !Empty(SR_GetGlobalOwner())
            ::cQueryOwner := AllTrim(SR_GetGlobalOwner())
         ELSEIF !Empty(::oSql:cOwner)
            ::cQueryOwner := AllTrim(::cOwner)
         ENDIF
         IF (!Empty(::cQueryOwner)) .AND. Right(::cQueryOwner, 1) != "."
            ::cQueryOwner += "."
         ENDIF
         IF Empty(::cQueryOwner)
            ::cQueryOwner := ""
         ENDIF
      ENDIF

      IF StrZero(::nLogMode, SQLLOGCHANGES_SIZE)[4] == "1" .OR. ::oSqlTransact == NIL
         SELF:execute("DELETE FROM " + ::cQueryOwner + "SR_MGMNTLOGCHG WHERE SPID_ = " + Str(::uSid),,,, .T.)
      ELSE
         ::oSqlTransact:execute("DELETE FROM " + ::cQueryOwner + "SR_MGMNTLOGCHG WHERE SPID_ = " + Str(::uSid),,,, .T.)
         ::oSqlTransact:FreeStatement()
         ::oSqlTransact:Commit(.T.)
      ENDIF
   ENDIF

Return SQL_SUCCESS

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:RuntimeErr(cOperation, cErr)

   Local oErr := ErrorNew()
   Local cDescr

   DEFAULT cOperation TO ::ClassName()
   DEFAULT cErr TO "RunTimeError"

   cDescr := AllTrim(cErr) + SR_CRLF + ;
             "Steatment handle  : " + SR_Val2Char(::hStmt) + SR_CRLF + ;
             "Connection handle : " + SR_Val2Char(::hDbc) + SR_CRLF + ;
             "RetCode           : " + SR_Val2Char(::nRetCode) + SR_CRLF

   ::RollBack()

   oErr:genCode := 99
   oErr:CanDefault := .F.
   oErr:Severity := ES_ERROR
   oErr:CanRetry := .T.
   oErr:CanSubstitute := .F.
   oErr:Description := cDescr + " - RollBack executed."
   oErr:subSystem := ::ClassName()
   oErr:operation := cOperation
   oErr:OsCode := 0

   SR_LogFile("sqlerror.log", {cDescr, SR_GetStack()})

   _SR_Throw(oErr)

Return NIL

//----------------------------------------------------------------------------//

FUNCTION SR_AdjustNum(a)

   Local b := AClone(a)
   Local i

   For i := 1 To Len(b)

      IF s_lNwgOldCompat
         IF b[i, 2] = "N"
            b[i, 3]++
         ENDIF
      ENDIF

      IF b[i, 2] = "N" .AND. b[i, 3] > 18
         b[i, 3] := 19
      ENDIF

      IF s_lNwgOldCompat
         IF b[i, 2] = "N" .AND. b[i, 4] >= (b[i, 3] - 1)
            b[i, 4] := Abs(b[i, 3] - 2)
         ENDIF
      ENDIF

      IF b[i, 2] = "M"
         b[i, 3] := 10
      ENDIF

   Next i

Return b

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:Connect(cDSN, cUser, cPassword, nVersion, cOwner, nSizeMaxBuff, lTrace, cConnect, nPrefetch, cTargetDB, nSelMeth, nEmptyMode, nDateMode, lCounter, lAutoCommit, nTimeout)

   Local hEnv := NIL
   Local hDbc := NIL
   //Local cVersion := "" (variable not used)
   //Local cSystemVers := "" (variable not used)
   Local cBuff //:= "" (value not used)
   Local aCon
   Local aItem
   Local aToken

   DEFAULT nVersion TO 1
   DEFAULT lTrace TO .F.
   DEFAULT nPreFetch TO 0
   DEFAULT cDSN TO ""
   DEFAULT lCounter TO .F.
   DEFAULT lAutoCommit TO .F. // by default support transactions

   ::lAutoCommit := lAutoCommit
   ::nVersion := nVersion
   ::cOwner := cOwner
   ::lCounter := lCounter
   ::nRetCode := 0
   ::nSizeMaxBuff := nSizeMaxBuff
   ::nPreFetch := nPrefetch
   ::lTrace := lTrace
   ::nSelMeth := nSelMeth
   ::nEmptyMode := nEmptyMode      // ( 0 = Grava NULLS, 1 = Grava o campo no próprio tamanho )
   ::nDateMode := nDateMode       // ( 0 = Utiliza o padrão do banco, como DATETIME ou TIMESTAMP, 1 = grava em Char(8) )
   ::cDsn := ""
   ::cUser := ""
   ::cPassword := ""
   ::cPort := NIL
   ::cHost := ""
   ::cDBS := ""
   ::cHost := ""
   ::cDrv := ""
   ::cDTB := ""
   ::cNetLibrary := ""
   ::oOdbc := SELF            // NewAge backwards compatible...
   ::oSql := SELF            // NewAge backwards compatible...
   ::cCharSet := NIL             // should be NIL or FB does not work
   ::lCluster := .F.
   ::lClustered := .F.

   IF ::lCounter
      ::lLowLevSqlDbg := (!Empty(GetEnv("QUERYDEBUGCOUNTER"))) .AND. Upper(GetEnv("QUERYDEBUGCOUNTER")) $ "Y,S,TRUE"
   ELSE
      ::lLowLevSqlDbg := (!Empty(GetEnv("QUERYDEBUG"))) .AND. Upper(GetEnv("QUERYDEBUG")) $ "Y,S,TRUE"
   ENDIF

   ::oHashActiveWAs := SR_SqlFastHash():new()

   IF cConnect == NIL .OR. Empty(cConnect)
      SR_MsgLogFile("Invalid connection string : " + SR_Val2Char(cConnect))
      ::nRetCode := SQL_ERROR
      Return SELF
   ELSE
      aCon := hb_atokens(cConnect, ";")

      For Each aItem In aCon

         IF Empty(aItem)
            Loop
         ENDIF

         aToken := hb_atokens(aItem, "=")
         cBuff := AllTrim(Upper(aToken[1]))
         IF Len(aToken) == 1
            AAdd(aToken, "")
         ENDIF
#ifdef __XHARBOUR__
         Do Case
         Case cBuff $ "|UID|UIID|USR|"
            ::cUser += aToken[2]
         Case cBuff == "PWD"
            ::cPassword += aToken[2]
         Case cBuff == "DSN"
            ::cDSN += aToken[2]
         Case cBuff == "DBS"
            ::cDBS += aToken[2]
         Case cBuff $ "|HST|OCI|MYSQL|PGS|SERVER|MARIA|MARIADB|" // MARIA is deprecated
            ::cHost += aToken[2]
         Case cBuff $ "|PRT|PORT|"
            ::cPort := Val(sr_val2char(aToken[2]))
         Case cBuff $ "|DRV|DRIVER|"
            ::cDRV += aToken[2]
         Case cBuff == "CHARSET"
            ::cCharSet := aToken[2]
         Case cBuff == "AUTOCOMMIT"
            ::nAutoCommit := Val(aToken[2])
         Case cBuff $ "|DTB|FB|FIREBIRD|FB3|FIREBIRD3|FB4|FIREBIRD4|FB5|FIREBIRD5|IB|TNS|DATABASE|"
            ::cDTB += aToken[2]
         Case cBuff == "TABLESPACE_DATA"
            ::cDsnTblData := aToken[2]
         Case cBuff == "TABLESPACE_INDEX"
            ::cDsnTblIndx := aToken[2]
         Case cBuff == "TABLESPACE_LOB"
            ::cDsnTblLob := aToken[2]
         Case cBuff == "CLUSTER"
            ::lCluster := Upper(aToken[2]) $ "Y,S,TRUE"
         Case cBuff == "OWNER" //.AND. Empty(::cOwner)
            ::cOwner := aToken[2]
            IF !Empty(::cOwner) .AND. Right(::cOwner, 1) != "."
               ::cOwner += "."
            ENDIF
         Case cBuff $ "|NETWORK|LIBRARY|NETLIBRARY|"
            ::cNetLibrary := aToken[2]
         Case cBuff == "APP"
            ::cApp := aToken[2]
         Case cBuff == "SSLCERT"
            ::sslcert := aToken[2]
         Case cBuff == "SSLKEY"
            ::sslkey := aToken[2]
         Case cBuff == "SSLROOTCERT"
            ::sslrootcert := aToken[2]
         Case cBuff == "SSLCRL"
            ::sslcrl := aToken[2]
         Case cBuff == "COMPRESS"
            ::lCompress := Upper(aToken[2]) $ "Y,S,TRUE"
//         Otherwise
//            SR_MsgLogFile("Invalid connection string entry : " + cBuff + " = " + SR_Val2Char(aToken[2]))
         EndCase
#else
         Switch cBuff
         Case "UID"
         Case "UIID"
         Case "USR"
            ::cUser += aToken[2]
            Exit
         Case "PWD"
            ::cPassword += aToken[2]
            Exit
         Case "DSN"
            ::cDSN += aToken[2]
            Exit
         Case "DBS"
            ::cDBS += aToken[2]
            Exit
         Case "HST"
         Case "OCI"
         Case "MYSQL"
         Case "PGS"
         Case "SERVER"
         Case "MARIA" // deprecated
         Case "MARIADB"
            ::cHost += aToken[2]
            Exit
         Case "PRT"
         Case "PORT"
            ::cPort := Val(sr_val2char(aToken[2]))
            Exit
         Case "DRV"
         Case "DRIVER"
            ::cDRV += aToken[2]
            Exit
         Case "CHARSET"
            ::cCharSet := aToken[2]
            Exit
         Case "AUTOCOMMIT"
            ::nAutoCommit := Val(aToken[2])
            Exit
         Case "DTB"
         Case "FB"
         Case "FIREBIRD"
         Case "FB3"
         Case "FIREBIRD3"
         Case "FB4"
         Case "FIREBIRD4"
         Case "FB5"
         Case "FIREBIRD5"
         Case "IB"
         Case "TNS"
         Case "DATABASE"
            ::cDTB += aToken[2]
            Exit
         Case "TABLESPACE_DATA"
            ::cDsnTblData := aToken[2]
            Exit
         Case "TABLESPACE_INDEX"
            ::cDsnTblIndx := aToken[2]
            Exit
         Case "TABLESPACE_LOB"
            ::cDsnTblLob := aToken[2]
            Exit
         Case "CLUSTER"
            ::lCluster := Upper(aToken[2]) $ "Y,S,TRUE"
            Exit
         Case "OWNER" //.AND. Empty(::cOwner)
            ::cOwner := aToken[2]
            IF !Empty(::cOwner) .AND. Right(::cOwner, 1) != "."
               ::cOwner += "."
            ENDIF
            Exit
         Case "NETWORK"
         Case "LIBRARY"
         Case "NETLIBRARY"
            ::cNetLibrary := aToken[2]
            Exit
         Case "APP"
            ::cApp := aToken[2]
            Exit
         Case "SSLCERT"
            ::sslcert := aToken[2]
            Exit
         Case "SSLKEY"
            ::sslkey := aToken[2]
            Exit
         Case "SSLROOTCERT"
            ::sslrootcert := aToken[2]
            Exit
         Case "SSLCRL"
            ::sslcrl := aToken[2]
            Exit
         Case "COMPRESS"
            ::lCompress := Upper(aToken[2]) $ "Y,S,TRUE"
//         Otherwise
//            SR_MsgLogFile("Invalid connection string entry : " + cBuff + " = " + SR_Val2Char(aToken[2]))
         EndSwitch
#endif
      Next
   ENDIF

   ::nSystemID := SQLRDD_RDBMS_UNKNOW
   ::ConnectRaw(cDSN, cUser, cPassword, nVersion, cOwner, nSizeMaxBuff, lTrace, AllTrim(cConnect), nPrefetch, cTargetDB, nSelMeth, nEmptyMode, nDateMode, lCounter, lAutoCommit, nTimeout)
   ::cLockWait := IIf(ISORACLE(), " WAIT " + Str(Int(::nLockWaitTime)), "")

Return SELF

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:SQLType(nType, cName, nLen)

   Local cType := "U"

   HB_SYMBOL_UNUSED(cName)

   DEFAULT nLen TO 0

   Switch nType
   Case SQL_CHAR
   Case SQL_VARCHAR
   Case SQL_NVARCHAR
   Case SQL_GUID
      IF IIf(s_lNwgOldCompat, nLen != 4000 .AND. nLen != 2000, .T.)
         cType := "C"
      ENDIF
      Exit
   Case SQL_SMALLINT
   Case SQL_TINYINT
      IF ::lQueryOnly
         cType := "N"
      ELSE
         cType := "L"
      ENDIF
      Exit
   Case SQL_BIT
      cType := "L"
      Exit
   Case SQL_BINARY
      cType := "L"
      Exit
   Case SQL_NUMERIC
   Case SQL_DECIMAL
   Case SQL_INTEGER
   Case SQL_BIGINT
   Case SQL_FLOAT
   Case SQL_REAL
   Case SQL_DOUBLE
      cType := "N"
      Exit
   //CASE SQL_DATE
   //CASE SQL_TIMESTAMP
   //CASE SQL_TYPE_TIMESTAMP
   //CASE SQL_TYPE_DATE
   Case SQL_DATE
   Case SQL_TYPE_DATE
      cType := "D"
      Exit
   Case SQL_TIME
      IF      ISPOSTGRESQL() ;
         .OR. ISMYSQL() ;
         .OR. ISMARIADB() ;
         .OR. ISFIREBIRD() ;
         .OR. ISFIREBIRD3() ;
         .OR. ISFIREBIRD4() ;
         .OR. ISFIREBIRD5()
         cType := "T"
      ELSE
         cType := "C"
      ENDIF
      Exit
   Case SQL_LONGVARCHAR
   Case SQL_DB2_CLOB
   Case SQL_FAKE_LOB
   Case SQL_LONGVARBINARY
      cType := "M"
      Exit
   Case SQL_VARBINARY
      IF ::nSystemID != SQLRDD_RDBMS_MSSQL7
         cType := "M"
      ENDIF
      IF ISMSSQL7()
         cType := "V"
      ENDIF
      Exit
   Case SQL_TIMESTAMP
   Case SQL_TYPE_TIMESTAMP
   Case SQL_DATETIME
      cType := "T"
   EndSwitch

   IF cType == "U"
      SR_MsgLogFile(SR_Msg(2) + SR_Val2CharQ(nType))
   ENDIF

Return cType

//----------------------------------------------------------------------------//

METHOD SR_CONNECTION:SQLLen(nType, nLen, nDec)

   //Local cType := "U" (variable not used)

   //HB_SYMBOL_UNUSED(cType)

   DEFAULT nDec TO -1

   Switch nType
   Case SQL_CHAR
   Case SQL_VARCHAR
   Case SQL_NVARCHAR
      IF IIf(s_lNwgOldCompat, nLen != 4000 .AND. nLen != 2000, .T.)
      ENDIF
      Exit
   Case SQL_SMALLINT
   Case SQL_TINYINT
      IF ::lQueryOnly
         nLen := 10
      ELSE
         nLen := 1
      ENDIF
      Exit
   Case SQL_BIT
      nLen := 1
      Exit
   Case SQL_NUMERIC
   Case SQL_DECIMAL
   Case SQL_INTEGER
   Case SQL_FLOAT
   Case SQL_REAL
   Case SQL_DOUBLE
      IF nLen > 19 .AND. nDec > 10 .AND. !(nLen == 38 .AND. nDec == 0)
         nLen := 20
         nDec := 6
      ENDIF
      IF !(nLen == 38 .AND. nDec == 0)
         nLen := Min(nLen, 20)
         nLen := Max(nLen, 1)
      ENDIF
      Exit
   Case SQL_DATE
   Case SQL_TIMESTAMP
   Case SQL_TYPE_TIMESTAMP
   Case SQL_TYPE_DATE
   Case SQL_DATETIME
      nLen := 8
      Exit
   Case SQL_TIME
      nLen := 8
      Exit
   Case SQL_LONGVARCHAR
   Case SQL_LONGVARBINARY
   Case SQL_FAKE_LOB
   Case SQL_VARBINARY
      nLen := 10
      Exit
   Case SQL_GUID
      nLen := 36
   EndSwitch

Return nLen

//----------------------------------------------------------------------------//

FUNCTION SR_SetNwgCompat(l)

   Local lOld := s_lNwgOldCompat

   IF l != NIL
      s_lNwgOldCompat := l
   ENDIF

Return lOld

//----------------------------------------------------------------------------//

FUNCTION SR_AutoCommit(nSet)

   Local nOld
   Local oSql

   oSql := SR_GetConnection()

   nOld := oSql:nAutoCommit

   IF HB_IsNumeric(nSet)
      oSql:nAutoCommit := nSet
   ENDIF

Return nOld

//----------------------------------------------------------------------------//

FUNCTION SR_AllInCache(lSet)

   Local lOld
   Local oSql

   oSql := SR_GetConnection()

   lOld := oSql:lAllInCache

   IF HB_IsLogical(lSet)
      oSql:lAllInCache := lSet
   ENDIF

Return lOld

//----------------------------------------------------------------------------//

FUNCTION SR_SetTraceLog(cLog)

   Local cOld
   Local oSql

   oSql := SR_GetConnection()

   cOld := oSql:cLowLevLogFile

   IF HB_IsChar(cLog)
      oSql:cLowLevLogFile := cLog
   ENDIF

Return cOld

//----------------------------------------------------------------------------//
