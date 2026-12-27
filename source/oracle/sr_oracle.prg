// SQLRDD Oracle Native Connection Class
// Copyright (c) 2003 - Marcelo Lombardo  <lombardo@uol.com.br>
// Copyright (c) 2003 - Luiz Rafal Culik Guimarães <luiz@xharbour.com.br>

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

#include "sqlora.ch"
#include "sqlrdd.ch"
#include "sqlrddpp.ch"
#include "msg.ch"
#include "sqlrddsetup.ch"

#define DEBUGSESSION     .F.
#define ARRAY_BLOCK      500

//-------------------------------------------------------------------------------------------------------------------//

CLASS SR_ORACLE FROM SR_CONNECTION

   DATA hdbc
   DATA nParamStart INIT 0

   DATA Is_logged_on
   DATA is_Attached
   DATA aBinds
   DATA aCurrLine

   METHOD ConnectRaw(cDSN, cUser, cPassword, nVersion, cOwner, nSizeMaxBuff, lTrace, cConnect, nPrefetch, cTargetDB, ;
      nSelMeth, nEmptyMode, nDateMode, lCounter, lAutoCommit) CONSTRUCTOR
   METHOD End()
   METHOD LastError()
   METHOD Commit(lNoLog)
   METHOD RollBack()
   METHOD IniFields(lReSelect, cTable, cCommand, lLoadCache, cWhere, cRecnoName, cDeletedName)
   METHOD ExecuteRaw(cCommand)
   METHOD AllocStatement()
   METHOD FreeStatement()
   METHOD FetchRaw(lTranslate, aFields)
   METHOD FieldGet(nField, aFields, lTranslate)
   METHOD MoreResults(aArray, lTranslate)
   METHOD BINDPARAM(lStart, lIn, nLen, cRet, nLenRet) //METHOD BINDPARAM(lStart, lIn, cRet, nLen)
   METHOD ConvertParams(c)
   METHOD WriteMemo(cFileName, nRecno, cRecnoName, aColumnsAndData)
   METHOD Getline(aFields, lTranslate, aArray)
   METHOD ExecSPRC(cComm, lMsg, lFetch, aArray, cFile, cAlias, cVar, nMaxRecords, lNoRecno, cRecnoName, cDeletedName, ;
      lTranslate, nLogMode)
   METHOD ExecSP(cComm, aReturn, nParam, aType)
   METHOD GetAffectedRows()

ENDCLASS

//-------------------------------------------------------------------------------------------------------------------//

METHOD SR_ORACLE:MoreResults(aArray, lTranslate)

   // parameters not used
   HB_SYMBOL_UNUSED(aArray)
   HB_SYMBOL_UNUSED(lTranslate)

Return -1

//-------------------------------------------------------------------------------------------------------------------//

METHOD SR_ORACLE:Getline(aFields, lTranslate, aArray)

   Local i

   DEFAULT lTranslate TO .T.

   IF aArray == NIL
      aArray := Array(Len(aFields))
   ELSEIF Len(aArray) < Len(aFields)
      ASize(aArray, Len(aFields))
   ENDIF

   IF ::aCurrLine == NIL
      SR_SQLO_LINEPROCESSED(::hDbc, 4096, aFields, ::lQueryOnly, ::nSystemID, lTranslate, aArray)
      ::aCurrLine := aArray
      Return aArray
   ENDIF

   For i := 1 To Len(aArray)
      aArray[i] := ::aCurrLine[i]
   Next i

Return aArray

//-------------------------------------------------------------------------------------------------------------------//

METHOD SR_ORACLE:FieldGet(nField, aFields, lTranslate)

   IF ::aCurrLine == NIL
      DEFAULT lTranslate TO .T.
      ::aCurrLine := Array(Len(aFields))
      SR_SQLO_LINEPROCESSED(::hDbc, 4096, aFields, ::lQueryOnly, ::nSystemID, lTranslate, ::aCurrLine)
   ENDIF

Return ::aCurrLine[nField]

//-------------------------------------------------------------------------------------------------------------------//

METHOD SR_ORACLE:FetchRaw(lTranslate, aFields)

   ::nRetCode := SQL_ERROR
   DEFAULT aFields TO ::aFields
   DEFAULT lTranslate TO .T.

   IF ::hDBC != NIL
      ::nRetCode := SR_SQLO_FETCH(::hDBC)
      ::aCurrLine := NIL
   ELSE
      ::RunTimeErr("", "SR_SQLO_FETCH - Invalid cursor state" + SR_CRLF + SR_CRLF + ;
         "Last command sent to database : " + SR_CRLF + ::cLastComm)
   ENDIF

Return ::nRetCode

//-------------------------------------------------------------------------------------------------------------------//

METHOD SR_ORACLE:FreeStatement()

   IF ::hDBC != NIL .AND. ::hstmt != NIL
      IF SR_SQLO_CLOSESTMT(::hDBC) != SQL_SUCCESS
         ::RunTimeErr("", "SR_SQLO_CLOSESTMT error" + SR_CRLF + SR_CRLF + ;
            "Last command sent to database : " + SR_CRLF + ::cLastComm)
      ENDIF
      ::hstmt := NIL
   ENDIF

Return NIL

//-------------------------------------------------------------------------------------------------------------------//

METHOD SR_ORACLE:AllocStatement()

   Local nRet := 0

   ::FreeStatement()

   IF ::lSetNext
      ::lSetNext := .F.
      nRet := ::SetStmtOptions(::nSetOpt, ::nSetValue)
      IF nRet != SQL_SUCCESS .AND. nRet != SQL_SUCCESS_WITH_INFO
         SR_MsgLogFile(SR_Msg(23) + " (" + AllTrim(Str(nRet)) + ") : " + ::LastError())
      ENDIF
   ENDIF

Return nRet

//-------------------------------------------------------------------------------------------------------------------//

METHOD SR_ORACLE:IniFields(lReSelect, cTable, cCommand, lLoadCache, cWhere, cRecnoName, cDeletedName)

   Local n
   Local nType := 0
   Local nLen := 0
   Local nNull := 0
   Local nDec := 0
   Local cName
   //Local _nLen
   //Local _nDec
   Local cType
   Local nLenField
   Local aFields
   Local nRet

   DEFAULT lReSelect TO .T.
   DEFAULT lLoadCache TO .F.
   DEFAULT cWhere TO ""
   DEFAULT cRecnoName TO SR_RecnoName()
   DEFAULT cDeletedName TO SR_DeletedName()

   IF lReSelect
      IF !Empty(cCommand)
         nRet := ::Execute(cCommand + IIf(::lComments, " /* Open Workarea with custom SQL command */", ""), .F.)
      ELSE
         nRet := ::Execute("SELECT A.* FROM " + cTable + " A " + ;
            IIf(lLoadCache, cWhere + " ORDER BY A." + cRecnoName, " WHERE 1 = 0") + ;
            IIf(::lComments, " /* Open Workarea */", ""), .F.)
      ENDIF

      IF nRet != SQL_SUCCESS .AND. nRet != SQL_SUCCESS_WITH_INFO
         Return NIL
      ENDIF
   ENDIF

   ::nFields := SR_SQLO_NUMCOLS(::hDBC)

   IF ::nFields < 0
      ::RunTimeErr("", "SR_SQLO_NUMCOLS Error" + SR_CRLF + Str(::nFields) + SR_CRLF + ;
         "Last command sent to database : " + ::cLastComm)
      Return NIL
   ENDIF

   aFields := Array(::nFields)

   For n := 1 To ::nFields

      IF (::nRetCode := SR_SQLO_DESCRIBECOL(::hDBC, n, @cName, @nType, @nLen, @nDec, @nNull)) != SQL_SUCCESS
         ::RunTimeErr("", "SR_SQLDescribeCol Error" + SR_CRLF + ::LastError() + SR_CRLF + ;
            "Last command sent to database : " + ::cLastComm)
        Return NIL
      ENDIF

      cName := Upper(AllTrim(cName))

      IF (nLen == 2000 .OR. nLen == 4000) .AND. SR_SetNwgCompat()
         nType := SQL_FAKE_LOB
      ENDIF

      nLenField := ::SQLLen(nType, nLen, @nDec)
      cType := ::SQLType(nType, cName, nLen)

      IF !::lQueryOnly .AND. cType == "N" .AND. nLenField == 38 .AND. nDec == 0
         cType := "L"
         nLenField := 1
         nType := SQL_BIT
      ENDIF

      IF cType == "U"
         ::RuntimeErr("", SR_Msg(21) + cName + " : " + Str(nType))
      ELSE
         aFields[n] := {cName, cType, nLenField, nDec, nNull, nType, , n, , ,}
      ENDIF

   Next n

   ::aFields := aFields

   IF lReSelect .AND. !lLoadCache
      ::FreeStatement()
   ENDIF

Return aFields

//-------------------------------------------------------------------------------------------------------------------//

METHOD SR_ORACLE:LastError()

Return SR_SQLO_GETERRORDESCR(::hDBC) + " retcode: " + sr_val2Char(::nRetCode) + " - " + ;
   AllTrim(Str(SR_SQLO_GETERRORCODE(::hDBC)))

//-------------------------------------------------------------------------------------------------------------------//

METHOD SR_ORACLE:ConnectRaw(cDSN, cUser, cPassword, nVersion, cOwner, nSizeMaxBuff, lTrace, cConnect, nPrefetch, cTargetDB, ;
   nSelMeth, nEmptyMode, nDateMode, lCounter, lAutoCommit)

   Local hDbc := 0
   Local nret
   Local cSystemVers
   Local aRet := {}

   // parameters not used
   HB_SYMBOL_UNUSED(cDSN)
   HB_SYMBOL_UNUSED(cUser)
   HB_SYMBOL_UNUSED(cPassword)
   HB_SYMBOL_UNUSED(nVersion)
   HB_SYMBOL_UNUSED(cOwner)
   HB_SYMBOL_UNUSED(nSizeMaxBuff)
   HB_SYMBOL_UNUSED(lTrace)
   HB_SYMBOL_UNUSED(nPrefetch)
   HB_SYMBOL_UNUSED(nSelMeth)
   HB_SYMBOL_UNUSED(nEmptyMode)
   HB_SYMBOL_UNUSED(nDateMode)
   HB_SYMBOL_UNUSED(lCounter)
   HB_SYMBOL_UNUSED(lAutoCommit)

   ::hStmt := NIL
   nret := SR_SQLO_CONNECT(::cUser + "/" + ::cPassWord + "@" + ::cDtb, @hDbc)
   IF nRet != SQL_SUCCESS .AND. nRet != SQL_SUCCESS_WITH_INFO
      ::nRetCode := nRet
      ::hDbc := hDbc
      SR_MsgLogFile("Connection Error: " + ::lastError() + " - Connection string: " + ::cUser + "/" + ;
         Replicate("*", Len(::cPassWord) ) + "@" + ::cDtb)
      Return Self
   ENDIF

   ::cConnect := cConnect
   ::hDbc := hDbc
   cTargetDB := "Oracle"
   cSystemVers := SR_SQLO_DBMSNAME(hDbc)

   ::cSystemName := cTargetDB
   ::cSystemVers := cSystemVers
   ::nSystemID := SQLRDD_RDBMS_ORACLE
   ::cTargetDB := Upper(cTargetDB)

   ::Exec("select sid from " + IIf(::lCluster, "g", "") + ;
      "v$session where AUDSID = sys_context('USERENV','sessionid')", .T., .T., @aRet)

   IF Len(aRet) > 0
      ::uSid := Val(Str(aRet[1, 1], 8, 0))
   ENDIF

Return Self

//-------------------------------------------------------------------------------------------------------------------//

METHOD SR_ORACLE:End()

   Local nRet

   IF !Empty(::hDbc)
     IF (nRet := SR_SQLO_DISCONNECT(::hDbc)) != SQL_SUCCESS
        SR_MsgLogFile("Error disconnecting : " + Str(nRet) + SR_CRLF + ::LastError())
     ENDIF
   ENDIF

   ::hEnv := 0
   ::hDbc := NIL

Return NIL

//-------------------------------------------------------------------------------------------------------------------//

METHOD SR_ORACLE:Commit(lNoLog)

   ::Super:Commit(lNoLog)

Return (::nRetcode := SR_SQLO_COMMIT(::hdbc))

//-------------------------------------------------------------------------------------------------------------------//

METHOD SR_ORACLE:RollBack()

   ::Super:RollBack()

Return (::nRetCode := SR_SQLO_ROLLBACK(::hDbc))

//-------------------------------------------------------------------------------------------------------------------//

METHOD SR_ORACLE:ExecuteRaw(cCommand)

   Local nRet

   IF Upper(Left(LTrim(cCommand), 6)) == "SELECT"
      ::hStmt := ::hDBC
      nRet := SR_SQLO_EXECUTE(::hDBC, cCommand)
      ::lResultSet := .T.
   ELSE
      ::hStmt := NIL
      nRet := SR_SQLO_EXECDIRECT(::hDBC, cCommand)
      ::lResultSet := .F.
   ENDIF

Return nRet

//-------------------------------------------------------------------------------------------------------------------//

Static Function ProcessParams(cSql, nBound)

   Local nPos
   Local cTemp := SubStr(cSql, 1, At("?" , cSql) - 1)
   Local lHasParen := RAt(")", cSql) > 0
   Local lHasPointComma := RAt(";", cSql) > 0
   Local aItens
   Local cOriginal := cTemp + " "
   Local xParam
   Local nParamBound := 0

   cSql := StrTran(cSql, cTemp, "")
   aItens := hb_aTokens("?", ",")

   For Each xParam In aItens
      nPos := SR_ENUMINDEX(xParam)
      cOriginal += AllTrim(":P" + StrZero(nPos, 3)) + " "
      nParamBound ++
   Next

  IF lhasParen
     cOriginal += ")"
  ENDIF

  IF lHasPointComma
     cOriginal += ";"
  ENDIF

  nBound := nParamBound

Return cOriginal

//-------------------------------------------------------------------------------------------------------------------//

METHOD SR_ORACLE:BINDPARAM(lStart, lIn, nLen, cRet, nLenRet)

   // parameters not used
   HB_SYMBOL_UNUSED(nLen)
   HB_SYMBOL_UNUSED(cRet)
   HB_SYMBOL_UNUSED(nLenRet)

   DEFAULT lIn TO .F.
   DEFAULT lStart TO .F.

   IF lStart
      ::AllocStatement()
      ::nParamStart := 1
   ELSE
      ::nParamStart++
   ENDIF

   //SR_OracleinBindParam(::hdbc, ::nParamStart, SQL_LONGVARCHAR, nLen, 0, @cRet, @nLenRet, lIn)

Return SELF

//-------------------------------------------------------------------------------------------------------------------//

METHOD SR_ORACLE:ConvertParams(c)

   Local nBound
   Local cRet := ProcessParams(c, @nBound)

Return cRet

//-------------------------------------------------------------------------------------------------------------------//

METHOD SR_ORACLE:WriteMemo(cFileName, nRecno, cRecnoName, aColumnsAndData)

Return SR_OracleWriteMemo(::hDbc, cFileName, nRecno, cRecnoName, aColumnsAndData)

//-------------------------------------------------------------------------------------------------------------------//

METHOD SR_ORACLE:ExecSP(cComm, aReturn, nParam, aType)

   Local i
   Local n
   Local nError

   DEFAULT aReturn TO {}
   DEFAULT aType TO {}
   DEFAULT nParam TO 1

   SR_oracleprePARE(::hdbc, cComm)

   SR_oraclebindalloc(::hdbc, nParam)

   For i := 1 To nParam
      n := -1
      IF Len(aType) > 0
         IF aType[i] == "N"
            n := 5
         ENDIF
      ENDIF
      SR_OracleinBindParam(::hdbc, i, n, 12, 0)
   Next i

#ifdef __XHARBOUR__
   TRY
      nError := SR_OracleExecDir(::hDbc)
   CATCH
      nerror := -1
   END
#else
   BEGIN SEQUENCE WITH __BreakBlock()
      nError := SR_OracleExecDir(::hDbc)
   RECOVER
      nerror := -1
   END SEQUENCE
#endif

   IF nError < 0
      ::RunTimeErr("", Str(SR_SQLO_GETERRORCODE(::hDbc), 4) + " - " + SR_SQLO_GETERRORDESCR(::hDbc))
   ELSE
   //IF nError >= 0
      For i := 1 To nParam
         AAdd(aReturn, SR_ORACLEGETBINDDATA(::hdbc, i))
      Next i
   ENDIF

   SR_ORACLEFREEBIND(::hdbc)
   SR_CLOSECURSOR(::hDbc)

Return nError

//-------------------------------------------------------------------------------------------------------------------//

METHOD SR_ORACLE:ExecSPRC(cComm, lMsg, lFetch, aArray, cFile, cAlias, cVar, nMaxRecords, lNoRecno, cRecnoName, cDeletedName, ;
   lTranslate, nLogMode)

   Local i
   Local n
   Local nAllocated := 0
   //Local nBlocks
   Local nError
   Local aFields
   //Local nCols :=0 (used in disabled code)
   Local aDb
   Local nFieldRec
   Local aMemo
   Local cFileTemp
   Local cEste
   Local nLenMemo
   Local nLinesMemo
   Local cCampo
   Local j

   HB_SYMBOL_UNUSED(nAllocated)

   DEFAULT nMaxRecords TO 999999999999
   DEFAULT cVar TO ":c1"

   // parameters not used
   HB_SYMBOL_UNUSED(nlogMode)

   ::AllocStatement()

   DEFAULT lMsg TO .T.
   DEFAULT lFetch TO .F.
   DEFAULT nMaxRecords TO 99999999999999
   DEFAULT lNoRecno TO .F.
   DEFAULT cRecnoName TO SR_RecnoName()
   DEFAULT cDeletedName TO SR_DeletedName()

#ifdef __XHARBOUR__
   TRY
      nError := SR_ORACLE_PROCCURSOR(::hDbc, cComm, cVar)
      //nError := SR_ORACLE_BINDCURSOR(::hDbc, cComm, cVar)
      ::cLastComm := cComm
   CATCH
      nError := -1
   END
#else
   BEGIN SEQUENCE WITH __BreakBlock()
      nError := SR_ORACLE_PROCCURSOR(::hDbc, cComm, cVar)
      //nError := SR_ORACLE_BINDCURSOR(::hDbc, cComm, cVar)
      ::cLastComm := cComm
   RECOVER
      nError := -1
   END SEQUENCE
#endif

   IF nError < 0
      IF lFetch
       //::RunTimeErr("", "SQLExecDirect Error Erro na STORE PROCEDURE")
       ::RunTimeErr("", Str(SR_SQLO_GETERRORCODE(::hDbc), 4) + " - " + SR_SQLO_GETERRORDESCR(::hDbc) + ::cLastComm)
      ENDIF
   ENDIF

   IF !Empty(cFile)
      HB_FNameSplit(cFile, , @cFileTemp)
      DEFAULT cAlias TO cFileTemp
   ENDIF

   //nCols := SR_SQLO_NUMCOLS(::hDbc)

   //FOR i := 1 To nCols
   //   SR_ORACLEBINDALLOC(::hDbc, i)
   //NEXT i

   aFields := ::iniFields(.F.)

   IF lFetch
      IF !Empty(cFile)

         aFields := ::IniFields(.F., , , , , cRecnoName, cDeletedName)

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
                  Case i = nFieldRec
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
         aFields := ::IniFields(.F., , , , , cRecnoName, cDeletedName, .T.)

         For i := 1 To Len(aFields)
            ::cResult += PadR(aFields[i, 1], IIf(aFields[i, 2] == "M", Max(Len(aFields[i, 1]), ;
               IIf(::lShowTxtMemo, 79, 30)), Max(Len(aFields[i, 1]), aFields[i, 3])), "-") + " "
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

      ELSE // Retorno deve ser para Array !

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

         n := 0
         aFields := ::IniFields(.F., , , , , cRecnoName, cDeletedName)

         Do While (::nRetCode := ::Fetch(, lTranslate)) = SQL_SUCCESS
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

   nerror := SR_SQLO_CLOSESTMT(::hDbc)

   IF nError < 0
      IF lFetch
         ::RunTimeErr("", "SQLExecDirect Error in close cursor Statement")
      ENDIF
   ENDIF

   ::freestatement()

   HB_SYMBOL_UNUSED(aFields)

Return  0

//-------------------------------------------------------------------------------------------------------------------//

FUNCTION SR_ExecuteSP(cComm, aReturn)

   Local nError
   Local oConn := SR_GetConnection()

   DEFAULT aReturn TO {}

   SR_oracleprePARE(oConn:hdbc, cComm)

   SR_oraclebindalloc(oConn:hdbc, 1)

   SR_OracleinBindParam(oConn:hdbc, 1, -1, 12, 0)

#ifdef __XHARBOUR__
   TRY
      nError := SR_OracleExecDir(oConn:hDbc)
   CATCH
      nerror := -1
   END
#else
   BEGIN SEQUENCE WITH __BreakBlock()
      nError := SR_OracleExecDir(oConn:hDbc)
   RECOVER
      nerror := -1
   END SEQUENCE
#endif

   IF nError >= 0
      AAdd(aReturn, SR_ORACLEGETBINDDATA(oConn:hdbc, 1))
   ENDIF

   SR_ORACLEFREEBIND(oConn:hdbc)
   SR_CLOSECURSOR(oConn:hDbc)

Return nError

//-------------------------------------------------------------------------------------------------------------------//

METHOD SR_ORACLE:GetAffectedRows()
Return SR_GETAFFECTROWS(::hdbc)

//-------------------------------------------------------------------------------------------------------------------//

#include "sr_oracle_bind.c"

//-------------------------------------------------------------------------------------------------------------------//
