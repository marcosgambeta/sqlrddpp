// SQLRDD Utilities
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
#xtranslate HB_TTOS([<x>]) => TTOS(<x>)
#xtranslate HB_TTOC([<x,...>]) => TTOC(<x>)
#xtranslate HB_DATETIME([<x,...>]) => DATETIME(<x>)
#endif

#include <hbclass.ch>
#include <common.ch>
#include <fileio.ch>
#include <error.ch>

#include "sqlodbc.ch"
#include "sqlrdd.ch"
#include "sqlrddpp.ch"
#include "msg.ch"
#include "sqlrddsetup.ch"

REQUEST HB_Deserialize
//REQUEST HB_DeserialNext
#define FH_ALLOC_BLOCK     32

Static s_DtAtiv, s_lHistorico
Static s__nCnt := 1
Static s_lCreateAsHistoric := .F.
Static s_lPostgreSQLEscapeString := .T.

#ifdef HB_C52_UNDOC
Static s_lNoAlert
#endif

//------------------------------------------------------------------------

FUNCTION SR_GoPhantom()

   IF IS_SQLRDD
      Return (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):sqlGoPhantom()
   ENDIF

Return NIL

//------------------------------------------------------------------------

FUNCTION SR_WorkareaFileName()

   IF Empty(Alias())
      Return ""
   ENDIF

   IF !IS_SQLRDD
      Return ""
   ENDIF

Return dbInfo(DBI_INTERNAL_OBJECT):cFileName

//------------------------------------------------------------------------

FUNCTION SR_dbStruct()

   IF Empty(Alias())
      Return {}
   ENDIF

   IF !IS_SQLRDD
      Return {}
   ENDIF

Return AClone(dbInfo(DBI_INTERNAL_OBJECT):aFields)

//------------------------------------------------------------------------

FUNCTION SR_MsgLogFile(uMsg, p1, p2, p3, p4, p5, p6, p7, p8)
   SR_LogFile("sqlerror.log", {uMsg, p1, p2, p3, p4, p5, p6, p7, p8})
Return NIL

//------------------------------------------------------------------------

FUNCTION SR_Val2Char(a, n1, n2)

   Switch ValType(a)
   Case "C"
   Case "M"
      Return a
   Case "N"
      IF n1 != NIL .AND. n2 != NIL
         Return Str(a, n1, n2)
      ENDIF
      Return Str(a)
   Case "D"
      Return DToC(a)
   Case "L"
      Return IIf(a, ".T.", ".F.")
   EndSwitch

Return ""

//------------------------------------------------------------------------

FUNCTION SR_LogFile(cFileName, aInfo, lAddDateTime)

   Local hFile
   Local cLine
   Local n

   Default lAddDatetime TO .T.

   IF lAddDateTime

      cLine := DToC(Date()) + " " + Time() + ": "

   ELSE

      cLine := ""

   ENDIF

   For n := 1 To Len(aInfo)
      IF aInfo[n] == NIL
         Exit
      ENDIF
      cLine += SR_Val2CharQ(aInfo[n]) + Chr(9)
   Next n

   cLine += SR_CRLF

   IF sr_phFile(cFileName)
      hFile := FOpen(cFileName, 1)
   ELSE
      hFile := FCreate(cFileName)
   ENDIF

   FSeek(hFile, 0, 2)
   FWrite(hFile, AllTrim(cLine))
   FClose(hFile)

Return NIL

//------------------------------------------------------------------------

FUNCTION SR_FilterStatus(lEnable)

   IF IS_SQLRDD
      IF HB_IsLogical(lEnable) 
         Return (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):lDisableFlts := !lEnable
      ELSE
         Return (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):lDisableFlts
      ENDIF
   ENDIF

Return .F.

//------------------------------------------------------------------------

FUNCTION SR_CreateConstraint(aSourceColumns, cTargetTable, aTargetColumns, cConstraintName)

   IF IS_SQLRDD
      Return (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):CreateConstraint(dbInfo(DBI_INTERNAL_OBJECT):cFileName, aSourceColumns, cTargetTable, aTargetColumns, cConstraintName)
   ENDIF

Return NIL

//------------------------------------------------------------------------

FUNCTION SR_DropConstraint(cConstraintName, lFKs)

   IF IS_SQLRDD
      Return (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):DropConstraint(dbInfo(DBI_INTERNAL_OBJECT):cFileName, cConstraintName, lFKs)
   ENDIF

Return NIL

//------------------------------------------------------------------------

FUNCTION SR_ChangeStruct(cTableName, aNewStruct)

   Local oWA
   Local lOk := .T.
   Local aToDrop := {}
   Local aToFix := {}
   Local i
   Local n
   Local cAlias
   Local nReg
   Local cTblName
   Local nAlias
   Local nOrd
   Local aDirect := {}

   IF Select() == 0
      SR_RuntimeErr(, "SR_ChengeStructure: Workarea not in use.")
   ENDIF

   IF Len(aNewStruct) < 1 .OR. !HB_IsArray(aNewStruct) .OR. !HB_IsArray(aNewStruct[1])
      SR_RuntimeErr(, "SR_ChengeStructure: Invalid arguments [2].")
   ENDIF

   IF IS_SQLRDD

      oWA := dbInfo(DBI_INTERNAL_OBJECT)

      IF (!Empty(cTableName)) .AND. oWA:cOriginalFN != Upper(AllTrim(cTableName))
         SR_RuntimeErr(, "SR_ChengeStructure: Invalid arguments [1]: " + cTableName)
      ENDIF

      cAlias := Alias()
      nAlias := Select()
      cTblName := oWA:cFileName
      nOrd := IndexOrd()
      nReg := RecNo()

      DBSetOrder(0)

      SR_LogFile("changestruct.log", {oWA:cFileName, "Original Structure:", e"\r\n" + sr_showVector(oWA:aFields)})
      SR_LogFile("changestruct.log", {oWA:cFileName, "New Structure:", e"\r\n" + sr_showVector(aNewStruct)})

      For i := 1 To Len(aNewStruct)
         aNewStruct[i, 1] := Upper(AllTrim(aNewStruct[i, 1]))
         IF (n := AScan(oWA:aFields, {|x|x[1] == aNewStruct[i, 1]})) > 0

            ASize(aNewStruct[i], Max(Len(aNewStruct[i]), 5))

            IF aNewStruct[i, 2] == oWA:aFields[n, 2] .AND. aNewStruct[i, 3] == oWA:aFields[n, 3] .AND. aNewStruct[i, 4] == oWA:aFields[n, 4]
               // Structure is identical. Only need to check for NOT NULL flag.
               IF aNewStruct[i, SR_FIELD_NULLABLE] != NIL .AND. aNewStruct[i, SR_FIELD_NULLABLE] !=  oWA:aFields[n, SR_FIELD_NULLABLE]
                  IF aNewStruct[i, SR_FIELD_NULLABLE]
                     SR_LogFile("changestruct.log", {oWA:cFileName, "Changing to nullable:", aNewStruct[i, 1]})
                     oWA:DropRuleNotNull(aNewStruct[i, 1])
                  ELSE
                     SR_LogFile("changestruct.log", {oWA:cFileName, "Changing to not null:", aNewStruct[i, 1]})
                     oWA:AddRuleNotNull(aNewStruct[i, 1])
                  ENDIF
               ENDIF
            ELSEIF oWA:oSql:nSystemID == SQLRDD_RDBMS_IBMDB2
               SR_LogFile("changestruct.log", {oWA:cFileName, "Column cannot be changed:", aNewStruct[i, 1], " - Operation not supported by back end database"})
            ELSEIF aNewStruct[i, 2] == "M" .AND. oWA:aFields[n, 2] == "C"
               AAdd(aToFix, AClone(aNewStruct[i]))
               SR_LogFile("changestruct.log", {oWA:cFileName, "Will Change data type of field:", aNewStruct[i, 1], "from", oWA:aFields[n, 2], "to", aNewStruct[i, 2]})
            ELSEIF aNewStruct[i, 2] == "C" .AND. oWA:aFields[n, 2] == "M"
               AAdd(aToFix, AClone(aNewStruct[i]))
               SR_LogFile("changestruct.log", {oWA:cFileName, "Warning: Possible data loss changing data type:", aNewStruct[i, 1], "from", oWA:aFields[n, 2], "to", aNewStruct[i, 2]})
            ELSEIF aNewStruct[i, 2] != oWA:aFields[n, 2]
               IF aNewStruct[i, 2] $"CN" .AND. oWA:aFields[n, 2] $"CN" .AND. oWA:oSql:nSystemID == SQLRDD_RDBMS_POSTGR

//                   IF "8.4" $ oWA:oSql:cSystemVers .OR. "9.0" $ oWA:oSql:cSystemVers
                  IF oWA:oSql:lPostgresql8 .AND. !oWA:oSql:lPostgresql83
                     AAdd(aDirect, AClone(aNewStruct[i]))
                  ELSE
                     AAdd(aToFix, AClone(aNewStruct[i]))
                  ENDIF
                  SR_LogFile("changestruct.log", {oWA:cFileName, "Warning: Possible data loss changing field types:", aNewStruct[i, 1], "from", oWA:aFields[n, 2], "to", aNewStruct[i, 2]})
               ELSE
                  SR_LogFile("changestruct.log", {oWA:cFileName, "ERROR: Cannot convert data type of field:", aNewStruct[i, 1], " from", oWA:aFields[n, 2], "to", aNewStruct[i, 2]})
               ENDIF
            ELSEIF aNewStruct[i, 3] >= oWA:aFields[n, 3] .AND. oWA:aFields[n, 2] $ "CN"

               AAdd(aDirect, AClone(aNewStruct[i]))
               SR_LogFile("changestruct.log", {oWA:cFileName, "Will Change field size:", aNewStruct[i, 1], "from", oWA:aFields[n, 3], "to", aNewStruct[i, 3]})
            ELSEIF aNewStruct[i, 3] < oWA:aFields[n, 3] .AND. oWA:aFields[n, 2] $ "CN"
               AAdd(aToFix, AClone(aNewStruct[i]))
               SR_LogFile("changestruct.log", {oWA:cFileName, "Warning: Possible data loss changing field size:", aNewStruct[i, 1], "from", oWA:aFields[n, 3], "to", aNewStruct[i, 3]})
            ELSE
               SR_LogFile("changestruct.log", {oWA:cFileName, "Column cannot be changed:", aNewStruct[i, 1]})
            ENDIF
         ELSE
            AAdd(aToFix, AClone(aNewStruct[i]))
            SR_LogFile("changestruct.log", {oWA:cFileName, "Will add column:", aNewStruct[i, 1]})
         ENDIF
      Next i

      For i := 1 To Len(oWA:aFields)
         IF (n := AScan(aNewStruct, {|x|x[1] == oWA:aFields[i, 1]})) == 0
            IF (!oWA:aFields[i, 1] == oWA:cRecnoName) .AND. (!oWA:aFields[i, 1] == oWA:cDeletedName) .AND. oWA:oSql:nSystemID != SQLRDD_RDBMS_IBMDB2
               AAdd(aToDrop, AClone(oWA:aFields[i]))
               SR_LogFile("changestruct.log", {oWA:cFileName, "Will drop:", oWA:aFields[i, 1]})
            ENDIF
         ENDIF
         HB_SYMBOL_UNUSED(n)
      Next i
      IF Len(aDirect) > 0 .AND. ( ;
              oWA:oSql:nSystemID == SQLRDD_RDBMS_FIREBR ;
         .OR. oWA:oSql:nSystemID == SQLRDD_RDBMS_FIREBR3 ;
         .OR. oWA:oSql:nSystemID == SQLRDD_RDBMS_FIREBR4 ;
         .OR. oWA:oSql:nSystemID == SQLRDD_RDBMS_FIREBR5 ;
         .OR. oWA:oSql:nSystemID == SQLRDD_RDBMS_MYSQL ;
         .OR. oWA:oSql:nSystemID == SQLRDD_RDBMS_MARIADB ;
         .OR. oWA:oSql:nSystemID == SQLRDD_RDBMS_ORACLE ;
         .OR. oWA:oSql:nSystemID == SQLRDD_RDBMS_MSSQL6 ;
         .OR. oWA:oSql:nSystemID == SQLRDD_RDBMS_MSSQL7 ;
         .OR. oWA:oSql:nSystemID == SQLRDD_RDBMS_CACHE ;
         .OR. oWA:oSql:nSystemID == SQLRDD_RDBMS_POSTGR)
         oWA:AlterColumnsDirect(aDirect, .T., .F., @aTofix)
      ENDIF

      IF Len(aToFix) > 0
         oWA:AlterColumns(aToFix, .T.)
      ENDIF

      For i := 1 To Len(aToDrop)
         IF aToDrop[i, 1] == "BACKUP_"
            oWA:DropColumn(aToDrop[i, 1], .F.)
         ELSE
            oWA:DropColumn(aToDrop[i, 1], .T.)
         ENDIF
      Next i

      SELECT (nALias)
      DBCloseArea()

      SR_CleanTabInfoCache()

      // recover table status

      SELECT (nAlias)
      DBUseArea(.F., "SQLRDD", cTblName, cAlias)
      IF OrdCount() >= nOrd
         DBSetOrder(nOrd)
      ENDIF
      DBGoTo(nReg)

   ELSE
      SR_RuntimeErr(, "SR_ChengeStructure: Not a SQLRDD workarea.")
   ENDIF

Return lOk

//------------------------------------------------------------------------

FUNCTION SR_SetCurrDate(d)

   IF IS_SQLRDD
      d := (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):SetCurrDate(d)
      IF d == NIL
         d := SR_GetActiveDt()
      ENDIF
   ENDIF

Return d

//------------------------------------------------------------------------

FUNCTION SR_QuickAppend(l)

   IF IS_SQLRDD
      l := (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):SetQuickAppend(l)
   ENDIF

Return l

//------------------------------------------------------------------------

FUNCTION SR_SetColPK(cColName)

   IF IS_SQLRDD
      (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):SetColPK(cColName)
      IF cColName == NIL
         cColName := (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):cColPK
      ENDIF
   ENDIF

Return cColName

//------------------------------------------------------------------------

FUNCTION SR_IsWAHist()

   IF IS_SQLRDD
      Return (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):lHistoric
   ENDIF

Return .F.

//------------------------------------------------------------------------

FUNCTION SR_SetReverseIndex(nIndex, lSet)

   Local lOldSet

   IF IS_SQLRDD .AND. nIndex > 0 .AND. nIndex <= Len((Select())->(dbInfo(DBI_INTERNAL_OBJECT)):aIndex)
      lOldSet := (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):aIndex[nIndex, SR_AINDEX_DESCEND_INDEX_ORDER]
      IF HB_IsLogical(lSet)
         (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):aIndex[nIndex, SR_AINDEX_DESCEND_INDEX_ORDER] := lSet
      ENDIF
   ENDIF

Return lOldSet

//------------------------------------------------------------------------

FUNCTION SR_SetNextDt(d)

   IF IS_SQLRDD
      (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):SetNextDt(d)
   ENDIF

Return NIL

//------------------------------------------------------------------------

FUNCTION SR_DisableHistoric()

   IF IS_SQLRDD
      (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):DisableHistoric()
      (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):Refresh()
   ENDIF

Return NIL

//------------------------------------------------------------------------

FUNCTION SR_EnableHistoric()

   IF IS_SQLRDD
      (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):EnableHistoric()
      (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):Refresh()
   ENDIF

Return NIL

//------------------------------------------------------------------------

FUNCTION SR_GetActiveDt()

Return s_DtAtiv

//------------------------------------------------------------------------

FUNCTION SR_SetActiveDt(d)

   DEFAULT d TO Date()

Return s_DtAtiv := d

//------------------------------------------------------------------------

FUNCTION SR_SetActiveDate(d)

   Local dOld := s_DtAtiv

   IF d != NIL
      s_DtAtiv := d
   ENDIF

Return dOld

//------------------------------------------------------------------------

Init Procedure SR_IniDtAtiv()

   s_DtAtiv := Date()

Return

//------------------------------------------------------------------------

FUNCTION SR_SetCreateAsHistoric(l)

   Local lOld := s_lCreateAsHistoric
   
   HB_SYMBOL_UNUSED(lOld)

   IF HB_IsLogical(l) 
      s_lCreateAsHistoric := l
   ENDIF

Return s_lCreateAsHistoric

//------------------------------------------------------------------------

FUNCTION SR_HasHistoric()

Return (s_lHistorico := .T.)

//------------------------------------------------------------------------

FUNCTION SR_cDBValue(uData, nSystemID)

   default nSystemID TO SR_GetConnection():nSystemID

Return SR_SubQuoted(ValType(uData), uData, nSystemID)

//------------------------------------------------------------------------

Static Function SR_SubQuoted(cType, uData, nSystemID)

   Local cRet
   Local cOldSet := SET(_SET_DATEFORMAT)

   Switch cType

   Case "C"
   Case "M"
      Switch nSystemID
      Case SQLRDD_RDBMS_ORACLE
         Return "'" + RTrim(StrTran(uData, "'", "'||" + "CHR(39)" + "||'")) + "'"
      Case SQLRDD_RDBMS_MSSQL7
         Return "'" + RTrim(StrTran(uData, "'", "'" + "'")) + "'"
      Case SQLRDD_RDBMS_POSTGR
         Return IIf(SR_GetPostgreSQLEscapeString(), "E'", "'") + StrTran(RTrim(StrTran(uData, "'", "'" + "'")), "\", "\\") + "'"
      SR_OTHERWISE
         Return "'" + RTrim(StrTran(uData, "'", "")) + "'"
      EndSwitch

   Case "D"
      Switch nSystemID
      Case SQLRDD_RDBMS_ORACLE
         Return "TO_DATE('" + RTrim(DToS(uData)) + "','YYYYMMDD')"
      Case SQLRDD_RDBMS_IBMDB2
      Case SQLRDD_RDBMS_ADABAS
         Return "'" + Transform(DToS(uData), "@R 9999-99-99") + "'"
      Case SQLRDD_RDBMS_SQLBAS
         Return "'" + SR_dtosDot(uData) + "'"
      Case SQLRDD_RDBMS_INFORM
         Return "'" + SR_dtoUS(uData) + "'"
      Case SQLRDD_RDBMS_INGRES
         Return "'" + SR_dtoDot(uData) + "'"
      Case SQLRDD_RDBMS_FIREBR
      Case SQLRDD_RDBMS_FIREBR3
      Case SQLRDD_RDBMS_FIREBR4
      Case SQLRDD_RDBMS_FIREBR5
         Return "'" + Transform(DToS(uData), "@R 9999/99/99") + "'"
      Case SQLRDD_RDBMS_CACHE
         Return "{d '" + Transform(DToS(IIf(Year(uData) < 1850, SToD("18500101"), uData)), "@R 9999-99-99") + "'}"
      SR_OTHERWISE
         Return "'" + DToS(uData) + "'"
      EndSwitch

   Case "N"
      Return LTrim(Str(uData))

   Case "L"
      Switch nSystemID
      Case SQLRDD_RDBMS_POSTGR
      Case SQLRDD_RDBMS_FIREBR3
      Case SQLRDD_RDBMS_FIREBR4
      Case SQLRDD_RDBMS_FIREBR5
         Return IIf(uData, "true", "false")
      Case SQLRDD_RDBMS_INFORM
         Return IIf(uData, "'t'", "'f'")
      SR_OTHERWISE
         Return IIf(uData, "1", "0")
      EndSwitch

   Case "T"
      IF Empty(uData)
         Return "NULL"
      ENDIF
      Switch nSystemID
      Case SQLRDD_RDBMS_POSTGR
         Return "'" + Transform(hb_ttos(uData), "@R 9999-99-99 99:99:99") + "'"
      Case SQLRDD_RDBMS_ORACLE
         Return " TIMESTAMP '" + Transform(hb_ttos(uData), "@R 9999-99-99 99:99:99") + "'"
      SR_OTHERWISE
         Set(_SET_DATEFORMAT, "yyyy-mm-dd")
         cRet := hb_ttoc(uData)
         Set(_SET_DATEFORMAT, cOldSet)
         Return "'" + cRet + "'"
      EndSwitch

   SR_OTHERWISE
      cRet := SR_STRTOHEX(HB_Serialize(uData))
      Return SR_SubQuoted("C", SR_SQL_SERIALIZED_SIGNATURE + Str(Len(cRet), 10) + cRet, nSystemID)

   EndSwitch

Return ""

//------------------------------------------------------------------------

FUNCTION SR_WriteTimeLog(cComm, oCnn, nLimisencos)

   Local nAlAtual := Select()
   Local TRACE_STRUCT := { ;
                           { "USUARIO",    "C", 10, 0 },;
                           { "DATA",       "D", 08, 0 },;
                           { "HORA",       "C", 08, 0 },;
                           { "CONTADOR",   "C", 01, 0 },;
                           { "TRANSCOUNT", "N", 10, 0 },;
                           { "COMANDO",    "M", 10, 0 },;
                           { "CUSTO",      "N", 12, 0 } ;
                         }

   HB_SYMBOL_UNUSED(oCnn)

#ifdef __XHARBOUR__
   TRY

      IF !sr_PhFile("long_qry.dbf")
         DBCreate("long_qry.dbf", TRACE_STRUCT, "DBFNTX")
      ENDIF

      Do While .T.
         DBUseArea(.T., "DBFNTX", "long_qry.dbf", "LONG_QRY", .T., .F.)
         IF !NetErr()
            Exit
         ENDIF
         hb_idleSleep(500 / 1000)
      EndDo

      LONG_QRY->(DBAppend())
      REPLACE LONG_QRY->DATA         WITH Date()
      REPLACE LONG_QRY->HORA         WITH Time()
      REPLACE LONG_QRY->COMANDO      WITH cComm
      REPLACE LONG_QRY->CUSTO        WITH nLimisencos
      LONG_QRY->(DBCloseArea())

   CATCH

   END
#else
   BEGIN SEQUENCE WITH __BreakBlock()

      IF !sr_PhFile("long_qry.dbf")
         DBCreate("long_qry.dbf", TRACE_STRUCT, "DBFNTX")
      ENDIF

      Do While .T.
         DBUseArea(.T., "DBFNTX", "long_qry.dbf", "LONG_QRY", .T., .F.)
         IF !NetErr()
            Exit
         ENDIF
         hb_idleSleep(500 / 1000)
      EndDo

      LONG_QRY->(DBAppend())
      REPLACE LONG_QRY->DATA         WITH Date()
      REPLACE LONG_QRY->HORA         WITH Time()
      REPLACE LONG_QRY->COMANDO      WITH cComm
      REPLACE LONG_QRY->CUSTO        WITH nLimisencos
      LONG_QRY->(DBCloseArea())

   RECOVER

   END SEQUENCE
#endif

   DBSelectArea(nAlAtual)

Return NIL

//------------------------------------------------------------------------

FUNCTION SR_uCharToVal(cVal, cType, nLen)

   Switch cType
   Case "C"
      IF nLen == NIL
         Return cVal
      ELSE
         Return PadR(cVal, nLen)
      ENDIF
   Case "M"
      Return cVal
   Case "D"
      Return CToD(cVal)
   Case "N"
      Return Val(cVal)
   Case "L"
      Return cVal $ "1.T.SYsy.t."
   EndSwitch

Return ""

//------------------------------------------------------------------------

FUNCTION SR_WriteDbLog(cComm, oCnn)

   Local nAlAtual := Select()
   Local TRACE_STRUCT := { ;
                           { "USUARIO",    "C", 10, 0 },;
                           { "DATA",       "D", 08, 0 },;
                           { "HORA",       "C", 08, 0 },;
                           { "CONTADOR",   "C", 01, 0 },;
                           { "TRANSCOUNT", "N", 10, 0 },;
                           { "COMANDO",    "M", 10, 0 } ;
                         }

   HB_SYMBOL_UNUSED(oCnn)

   DEFAULT cComm TO ""

#ifdef __XHARBOUR__
   TRY

      IF !sr_phFile("sqllog.dbf")
         DBCreate("sqllog.dbf", TRACE_STRUCT, "DBFNTX")
      ENDIF

      Do While .T.
         DBUseArea(.T., "DBFNTX", "sqllog.dbf", "SQLLOG", .T., .F.)
         IF !NetErr()
            Exit
         ENDIF
         hb_idleSleep(500 / 1000)
      EndDo

      SQLLOG->(DBAppend())
      REPLACE SQLLOG->DATA         WITH Date()
      REPLACE SQLLOG->HORA         WITH Time()
      REPLACE SQLLOG->COMANDO      WITH cComm
      SQLLOG->(DBCloseArea())

   CATCH

   END
#else
   BEGIN SEQUENCE WITH __BreakBlock()

      IF !sr_phFile("sqllog.dbf")
         DBCreate("sqllog.dbf", TRACE_STRUCT, "DBFNTX")
      ENDIF

      Do While .T.
         DBUseArea(.T., "DBFNTX", "sqllog.dbf", "SQLLOG", .T., .F.)
         IF !NetErr()
            Exit
         ENDIF
         hb_idleSleep(500 / 1000)
      EndDo

      SQLLOG->(DBAppend())
      REPLACE SQLLOG->DATA         WITH Date()
      REPLACE SQLLOG->HORA         WITH Time()
      REPLACE SQLLOG->COMANDO      WITH cComm
      SQLLOG->(DBCloseArea())

   RECOVER

   END SEQUENCE
#endif

   DBSelectArea(nAlAtual)

Return NIL

//------------------------------------------------------------------------

FUNCTION SR_ShowVector(a)

   Local cRet := ""
   Local i

   IF HB_IsArray(a) 

      cRet := "{"

      For i := 1 To Len(a)

         IF HB_IsArray(a[i])
            cRet += SR_showvector(a[i]) + IIf(i == Len(a), "", ",") + SR_CRLF
         ELSE
            cRet += SR_Val2CharQ(a[i]) + IIf(i == Len(a), "", ",")
         ENDIF

      Next i

      cRet += "}"

   ELSE

      cRet += SR_Val2CharQ(a)

   ENDIF

Return cRet

//------------------------------------------------------------------------

FUNCTION SR_Val2CharQ(uData)

   Local cType := ValType(uData)

   Switch cType
   Case "C"
      //Return (["] + uData + ["])
      Return AllTrim(uData)
   Case "N"
      Return AllTrim(Str(uData))
   Case "D"
      Return DToC(uData)
   Case "T"
      Return hb_ttoc(uData)
   Case "L"
      Return IIf(uData, ".T.", ".F.")
   Case "A"
      Return "{Array}"
   Case "O"
      Return "{Object}"
   Case "B"
      Return "{||Block}"
   SR_OTHERWISE
      Return "NIL"
   EndSwitch

Return "NIL"

//------------------------------------------------------------------------

FUNCTION SR_BlankVar(cType, nLen, nDec)

   Local nVal

   HB_SYMBOL_UNUSED(nDec) // To remove warning

   Switch cType
   Case "C"
   Case "M"
      Return Space(nLen)
   Case "L"
      Return .F.
   Case "D"
      Return CToD("")
   Case "N"
      IF nDec > 0
         Switch ndec
         Case 1
            nVal := 0.0
            Exit
         Case 2
            nVal := 0.00
            Exit
         Case 3
            nVal := 0.000
            Exit
         Case 4
            nVal := 0.0000
            Exit
         Case 5
            nVal := 0.00000
            Exit
         Case 6
            nVal := 0.000000
            Exit
         SR_OTHERWISE
            nVal := 0.00
         EndSwitch
         Return nVal
      ENDIF
      Return 0
   Case "T"
      Return hb_datetime(0, 0, 0, 0, 0, 0, 0)
   EndSwitch

Return ""

//------------------------------------------------------------------------

FUNCTION SR_HistExpression(n, cTable, cPK, CurrDate, nSystem)

   Local cRet
   Local cAl1
   Local cAl2
   Local cAlias
   Local oCnn

   oCnn := SR_GetConnection()

   cAlias := "W" + StrZero(++s__nCnt, 3)
   cAl1 := "W" + StrZero(++s__nCnt, 3)
   cAl2 := "W" + StrZero(++s__nCnt, 3)
   HB_SYMBOL_UNUSED(cAl2)

   IF s__nCnt >= 995
      s__nCnt := 1
   ENDIF

   DEFAULT CurrDate TO SR_GetActiveDt()
   DEFAULT n TO 0
   DEFAULT nSystem TO oCnn:nSystemID

   cRet := "SELECT " + cAlias + ".* FROM " + cTable + " " + cAlias + " WHERE " + SR_CRLF

   cRet += "(" + cAlias + ".DT__HIST = (SELECT" + IIf(n = 3, " MIN(", " MAX(") + cAl1 + ".DT__HIST) FROM "
   cRet += cTable + " " + cAl1 + " WHERE " + cAlias + "." + cPK + "="
   cRet += cAl1 + "." + cPk

   IF n = 0
      cRet += " AND " + cAl1 + ".DT__HIST <= " + SR_cDBValue(CurrDate)
   ENDIF

   cRet += "))"

Return cRet

//------------------------------------------------------------------------

FUNCTION SR_HistExpressionWhere(n, cTable, cPK, CurrDate, nSystem, cAlias)

   Local cRet
   Local cAl1
   Local cAl2
   Local oCnn

   oCnn := SR_GetConnection()

   cAl1 := "W" + StrZero(++s__nCnt, 3)
   cAl2 := "W" + StrZero(++s__nCnt, 3)
   HB_SYMBOL_UNUSED(cAl2)

   IF s__nCnt >= 995
      s__nCnt := 1
   ENDIF

   DEFAULT CurrDate TO SR_GetActiveDt()
   DEFAULT n TO 0
   DEFAULT nSystem TO oCnn:nSystemID

   cRet := ""

   cRet += "(" + cAlias + ".DT__HIST = (SELECT" + IIf(n = 3, " MIN(", " MAX(") + cAl1 + ".DT__HIST) FROM "
   cRet += cTable + " " + cAl1 + " WHERE " + cAlias + "." + cPK + "="
   cRet += cAl1 + "." + cPk

   IF n = 0
      cRet += " AND " + cAl1 + ".DT__HIST <= " + SR_cDBValue(CurrDate)
   ENDIF

   cRet += "))"

Return cRet

//------------------------------------------------------------------------

FUNCTION SR_SetNextSvVers(lVers)

   IF IS_SQLRDD
      (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):lVers := lVers
   ENDIF

Return NIL

//------------------------------------------------------------------------

FUNCTION SR_GetRddName(nArea)

   DEFAULT nArea TO Select()

   Do Case
   Case Empty(Alias(nArea))
      Return "    "
   Otherwise
      Return (nArea)->(RddName())
   EndCase

Return ""

//------------------------------------------------------------------------

FUNCTION SR_IsSQLWorkarea()

Return "*" + SR_GetRddName() + "*" $ "*SQLRDD*ODBCRDD*SQLEX*"

//------------------------------------------------------------------------

FUNCTION SR_OrdCondSet(cForSql, cForxBase)

   IF IS_SQLRDD
      (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):OrdSetForClause(cForSql, cForxBase)
   ENDIF

Return NIL

//------------------------------------------------------------------------

FUNCTION SR_SetJoin(nAreaTarget, cField, nAlias, nOrderTarget)

   HB_SYMBOL_UNUSED(nAreaTarget)
   HB_SYMBOL_UNUSED(cField)
   HB_SYMBOL_UNUSED(nAlias)
   HB_SYMBOL_UNUSED(nOrderTarget)

   SR_RuntimeErr(, "SR_SetJoin() is no longer supported")

Return NIL

//------------------------------------------------------------------------

FUNCTION SR_AddRuleNotNull(cCol)

   Local lRet

   IF IS_SQLRDD
      lRet := (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):AddRuleNotNull(cCol)
      SR_CleanTabInfoCache()
      Return lRet
   ENDIF

Return .F.

//------------------------------------------------------------------------

FUNCTION SR_Deserialize(uData)

   //Local ctemp
   //Local cdes
   //Localchex

   // cTemp := udata
   // altd()
   // cHex := SR_HEXTOSTR(SubStr(uData, 21, Val(SubStr(uData, 11, 10))))
   // cdes := sr_Deserialize1(cHex)
   // tracelog(udata, chex, cdes)
   // Return cdes

Return SR_Deserialize1(SR_HEXTOSTR(SubStr(uData, 21, Val(SubStr(uData, 11, 10)))))

//------------------------------------------------------------------------

FUNCTION SR_DropRuleNotNull(cCol)

   Local lRet

   IF IS_SQLRDD
      lRet := (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):DropRuleNotNull(cCol)
      SR_CleanTabInfoCache()
      Return lRet
   ENDIF

Return .F.

//------------------------------------------------------------------------

FUNCTION SR_LastSQLError()

   IF IS_SQLRDD
      Return (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):oSql:cSQLError
   ENDIF

Return ""

//------------------------------------------------------------------------

FUNCTION SR_SetFilter(cFlt)

   Local oWA
   Local uRet

   IF IS_SQLRDD
      oWA := (Select())->(dbInfo(DBI_INTERNAL_OBJECT))
      uRet := oWA:cFilter
      IF !Empty(cFlt)
         oWA:cFilter := cFlt
         oWA:Refresh()
      ELSEIF HB_IsString(cFlt) 
         oWA:cFilter := ""
      ENDIF
   ENDIF

Return uRet

//------------------------------------------------------------------------

FUNCTION SR_ResetStatistics()

   IF IS_SQLRDD
      (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):ResetStatistics()
   ENDIF

Return NIL

//------------------------------------------------------------------------

FUNCTION SR_GetnConnection()

   IF IS_SQLRDD
      Return (Select())->(dbInfo(DBI_INTERNAL_OBJECT):oSql:nID)
   ENDIF

Return 0

//------------------------------------------------------------------------

FUNCTION SR_HasFilters()

   IF IS_SQLRDD
      Return (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):HasFilters()
   ENDIF

Return .F.

//------------------------------------------------------------------------

FUNCTION SR_dbRefresh()

   Local oWA

   IF IS_SQLRDD
      oWA := (Select())->(dbInfo(DBI_INTERNAL_OBJECT))
      oWA:Refresh()
      IF !oWA:aInfo[SR_AINFO_EOF]
         oWA:sqlGoTo(oWA:aInfo[SR_AINFO_RECNO])
      ELSE
         oWA:sqlGoPhantom()
      ENDIF
   ENDIF

Return NIL

//------------------------------------------------------------------------

CLASS SR_SqlFastHash

   DATA hHash
   DATA nPartSize

   METHOD New(nPartSize)
   METHOD Insert(uHashKey, xValue)
   METHOD Find(uHashKey, nIndex, nPart)    // nIndex and nPart by ref
   METHOD Delete(uHashKey)
   METHOD Update(uHashKey, uValue)
   METHOD UpdateIndex(nPos, nPart, uValue)
   METHOD Haeval(bExpr)

ENDCLASS

//------------------------------------------------------------------------

METHOD SR_SqlFastHash:Haeval(bExpr)

Return hb_Heval(::hHash, bExpr)

//------------------------------------------------------------------------

METHOD SR_SqlFastHash:New(nPartSize)

   ::nPartSize := nPartSize
   ::hHash := {=>}
   //IF nPartSize != NIL // TODO: Harbour dont have HSetPartition
   //   HSetPartition(::hHash, nPartSize)
   //ENDIF

Return Self

//------------------------------------------------------------------------

METHOD SR_SqlFastHash:Insert(uHashKey, xValue)

   IF Len(::hHash) > HASH_TABLE_SIZE
      ::hHash := {=>}          // Reset hash table
      HB_GCALL(.T.)            // Release memory blocks
   ENDIF

   ::hHash[uHashKey] := xValue

Return .T.

//------------------------------------------------------------------------

METHOD SR_SqlFastHash:Find(uHashKey, nIndex, nPart)

   Local aData

   nIndex := hb_HPos(::hHash, uHashKey)

   IF nIndex > 0
#ifdef __XHARBOUR__
      aData := HGETVALUEAT(::hHash, nIndex)
#else
      aData := hb_HValueAt(::hHash, nIndex)
#endif
   ENDIF

   nPart := 1     // Compatible with old version

Return aData

//------------------------------------------------------------------------

METHOD SR_SqlFastHash:Delete(uHashKey)

   Local nIndex := 0
   
   HB_SYMBOL_UNUSED(nIndex)

   nIndex := hb_HPos(::hHash, uHashKey)

   IF nIndex > 0
      hb_HDelAt(::hHash, nIndex)
      Return .T.
   ENDIF

Return .F.

//------------------------------------------------------------------------

METHOD SR_SqlFastHash:Update(uHashKey, uValue)

   Local nIndex := 0
   
   HB_SYMBOL_UNUSED(nIndex)

   nIndex := hb_HPos(::hHash, uHashKey)

   IF nIndex > 0
#ifdef __XHARBOUR__
      HSETVALUEAT(::hHash, nIndex, uValue)
#else
      hb_HValueAt(::hHash, nIndex, uValue)
#endif
      Return .T.
   ENDIF

Return .F.

//------------------------------------------------------------------------

METHOD SR_SqlFastHash:UpdateIndex(nPos, nPart, uValue)

   // nPart not used - Compatible with old version
   HB_SYMBOL_UNUSED(nPart)
#ifdef __XHARBOUR__
   HSETVALUEAT(::hHash, nPos, uValue)
#else
   hb_HValueAt(::hHash, nPos, uValue)
#endif

Return .F.

//------------------------------------------------------------------------

FUNCTION SR_BeginTransaction(nCnn)

   Local oCnn

   IF HB_IsObject(nCnn)
      oCnn := nCnn
   ELSE
      oCnn := SR_GetConnection(nCnn)
   ENDIF

   IF oCnn != NIL
      IF oCnn:nTransacCount == 0       // Commit any changes BEFORE Begin Transaction
         oCnn:Commit()
      ENDIF
      oCnn:nTransacCount ++

      IF oCnn:nSystemID == SQLRDD_RDBMS_CACHE
         oCnn:Exec("START TRANSACTION %COMMITMODE EXPLICIT ISOLATION LEVEL READ COMMITTED")
//         oCnn:Exec("START TRANSACTION %COMMITMODE EXPLICIT")
      ENDIF

   ENDIF

Return NIL

//------------------------------------------------------------------------

FUNCTION SR_CommitTransaction(nCnn)

   Local oCnn

   IF HB_IsObject(nCnn)
      oCnn := nCnn
   ELSE
      oCnn := SR_GetConnection(nCnn)
   ENDIF

   IF oCnn != NIL
      IF (oCnn:nTransacCount - 1) == 0
         oCnn:Commit()
         oCnn:nTransacCount := 0
      ELSEIF (oCnn:nTransacCount - 1) > 0
         oCnn:nTransacCount--
      ENDIF
   ENDIF

Return NIL

//------------------------------------------------------------------------

FUNCTION SR_SetAppSite(nCnn, cSite)

   Local oCnn
   Local cOld

   IF HB_IsObject(nCnn)
      oCnn := nCnn
   ELSE
      oCnn := SR_GetConnection(nCnn)
   ENDIF

   IF oCnn != NIL
      cOld := oCnn:cSite
      IF cSite != NIL
         oCnn:cSite := cSite
      ENDIF
   ENDIF

Return cOld

//------------------------------------------------------------------------

FUNCTION SR_SetConnectionLogChanges(nCnn, nOpt)

   Local oCnn
   Local nOld

   IF HB_IsObject(nCnn)
      oCnn := nCnn
   ELSE
      oCnn := SR_GetConnection(nCnn)
   ENDIF

   IF oCnn != NIL
      nOld := oCnn:nLogMode
      IF nOpt != NIL
         oCnn:nLogMode := nOpt
      ENDIF
   ENDIF

Return nOld

//------------------------------------------------------------------------

FUNCTION SR_SetAppUser(nCnn, cUsername)

   Local oCnn
   Local cOld

   IF HB_IsObject(nCnn)
      oCnn := nCnn
   ELSE
      oCnn := SR_GetConnection(nCnn)
   ENDIF

   IF oCnn != NIL
      cOld := oCnn:cAppUser
      IF cUsername != NIL
         oCnn:cAppUser := cUsername
      ENDIF
   ENDIF

Return cOld

//------------------------------------------------------------------------

FUNCTION SR_SetALockWait(nCnn, nSeconds)

   Local oCnn
   Local nOld

   IF HB_IsObject(nCnn)
      oCnn := nCnn
   ELSE
      oCnn := SR_GetConnection(nCnn)
   ENDIF

   IF oCnn != NIL
      nOld := oCnn:nLockWaitTime
      oCnn:nLockWaitTime := nSeconds
   ENDIF

Return nOld

//------------------------------------------------------------------------

FUNCTION SR_RollBackTransaction(nCnn)

   Local oCnn

   IF HB_IsObject(nCnn)
      oCnn := nCnn
   ELSE
      oCnn := SR_GetConnection(nCnn)
   ENDIF

   IF oCnn != NIL
      IF oCnn:nTransacCount >  0
         oCnn:nTransacCount := 0
         // Should CLEAN UP ALL workareas BEFORE issue the ROLLBACK
         _SR_ScanExecAll({|y, x|HB_SYMBOL_UNUSED(y), AEval(x, {|z|z:Refresh(.F.)})})
         oCnn:RollBack()
      ENDIF
   ENDIF

Return NIL

//------------------------------------------------------------------------

FUNCTION SR_TransactionCount(nCnn)

   Local oCnn

   IF HB_IsObject(nCnn)
      oCnn := nCnn
   ELSE
      oCnn := SR_GetConnection(nCnn)
   ENDIF

   IF oCnn != NIL
      Return oCnn:nTransacCount
   ENDIF

Return 0

//------------------------------------------------------------------------

FUNCTION SR_EndTransaction(nCnn)

   Local oCnn

   IF HB_IsObject(nCnn)
      oCnn := nCnn
   ELSE
      oCnn := SR_GetConnection(nCnn)
   ENDIF

   IF oCnn != NIL
      IF oCnn:nTransacCount >  0
         oCnn:Commit()
         oCnn:nTransacCount := 0
      ENDIF
   ENDIF

Return NIL

//------------------------------------------------------------------------

FUNCTION SR_RuntimeErr(cOperation, cErr)

   Local oErr := ErrorNew()
   Local cDescr

   DEFAULT cOperation TO "SQLRDD"
   DEFAULT cErr TO "RunTimeError"

   cDescr := AllTrim(cErr)

   oErr:genCode := 99
   oErr:CanDefault := .F.
   oErr:Severity := ES_ERROR
   oErr:CanRetry := .T.
   oErr:CanSubstitute := .F.
   oErr:Description := cDescr + " - RollBack executed."
   oErr:subSystem := "SQLRDD"
   oErr:operation := cOperation
   oErr:OsCode := 0

   SR_LogFile("sqlerror.log", {cDescr})

   _SR_Throw(oErr)

Return NIL

//------------------------------------------------------------------------

FUNCTION SR_dbCount()

   IF IS_SQLRDD
      Return (Select())->(dbInfo(DBI_INTERNAL_OBJECT)):KeyCount()
   ENDIF

Return 0

//------------------------------------------------------------------------

FUNCTION SR_GetStack()

   Local i := 1
   Local cErrorLog := ""

   Do While (i < 70)
      IF !Empty(ProcName(i))
         cErrorLog += SR_CRLF + Trim(ProcName(i)) + "     Linha : " + AllTrim(Str(ProcLine(i)))
      ENDIF
      i++
   EndDo

Return cErrorLog

//------------------------------------------------------------------------

// Alert() copied as SQLBINDBYVAL() -> DEMO banner protection

//#include "hbsetup.ch"
#include "box.ch"
#include <common.ch>
#include <inkey.ch>
#include "setcurs.ch"

// TOFIX: Clipper defines a clipped window for Alert() [vszakats]

// NOTE: Clipper will return NIL if the first parameter is not a string, but
//       this is not documented. This implementation converts the first
//       parameter to a string if another type was passed. You can switch back
//       to Clipper compatible mode by defining constant
//       HB_C52_STRICT. [vszakats]

// NOTE: Clipper handles these buttons { "Ok", "", "Cancel" } in a buggy way.
//       This is fixed. [vszakats]

// NOTE: nDelay parameter is a Harbour extension.

#define INRANGE(xLo, xVal, xHi)       (xVal >= xLo .AND. xVal <= xHi)

FUNCTION SR_SQLBINDBYVAL(xMessage, aOptions, cColorNorm, nDelay)

   Local nChoice
   Local aSay
   Local nPos
   Local nWidth
   Local nOpWidth
   Local nInitRow
   Local nInitCol
   Local nKey
   Local aPos
   Local nCurrent
   Local aHotkey
   Local aOptionsOK
   Local cEval
   Local cColorHigh

   Local nOldRow
   Local nOldCol
   Local nOldCursor
   Local cOldScreen

   Local nOldDispCount
   Local nCount
   Local nLen
   Local sCopy
   Local lWhile

   Local cColorStr
   Local cColorPair1
   Local cColorPair2
   Local cColor11
   Local cColor12
   Local cColor21
   Local cColor22
   Local nCommaSep
   Local nSlash

#ifdef HB_COMPAT_C53
   Local nMRow
   Local nMCol
#endif

   // TOFIX: Clipper decides at runtime, whether the GT is linked in,
   //        if it is not, the console mode is choosen here. [vszakats]
   Local lConsole := .F.

#ifdef HB_C52_UNDOC

   DEFAULT s_lNoAlert TO hb_argCheck("NOALERT")

   IF s_lNoAlert
      Return NIL
   ENDIF

#endif

   aSay := {}

#ifdef HB_C52_STRICT

   IF !ISCHARACTER(xMessage)
      Return NIL
   ENDIF

   Do While (nPos := At(";", xMessage)) != 0
      AAdd(aSay, Left(xMessage, nPos - 1))
      xMessage := SubStr(xMessage, nPos + 1)
   EndDo
   AAdd(aSay, xMessage)

#else

   IF PCount() == 0
      Return NIL
   ENDIF

   IF ISARRAY(xMessage)

      For Each cEval In xMessage
         IF ISCHARACTER(cEval)
            AAdd(aSay, cEval)
         ENDIF
      Next

   ELSE

      Switch ValType(xMessage)
      Case "C"
      Case "M"
         Exit
      Case "N"
         xMessage := LTrim(Str(xMessage))
         Exit
      Case "D"
         xMessage := DToC(xMessage)
         Exit
      Case "T"
         xMessage := hb_TToC(xMessage)
         Exit
      Case "L"
         xMessage := IIf(xMessage, ".T.", ".F.")
         Exit
      Case "O"
         xMessage := xMessage:className + " Object"
         Exit
      Case "B"
         xMessage := "{||...}"
         Exit
      SR_OTHERWISE
         xMessage := "NIL"
      EndSwitch

      Do While (nPos := At(";", xMessage)) != 0
         AAdd(aSay, Left(xMessage, nPos - 1))
         xMessage := SubStr(xMessage, nPos + 1)
      EndDo
      AAdd(aSay, xMessage)

      For Each xMessage In aSay

         IF (nLen := Len(xMessage)) > 58
            HB_SYMBOL_UNUSED(nLen)
            For nPos := 58 To 1 Step -1
               IF xMessage[nPos] $ (" " + Chr(9))
                  Exit
               ENDIF
            Next nPos

            IF nPos == 0
               nPos := 58
            ENDIF

            sCopy := xMessage
            aSay[SR_ENUMINDEX(xMessage)] := RTrim(Left(xMessage, nPos))

            IF Len(aSay) == SR_ENUMINDEX(xMessage)
               AAdd(aSay, SubStr(sCopy, nPos + 1))
            ELSE
               aIns(aSay, SR_ENUMINDEX(xMessage) + 1, SubStr(sCopy, nPos + 1), .T.)
            ENDIF
        ENDIF
      Next

   ENDIF

#endif

   IF !ISARRAY(aOptions)
      aOptions := {}
   ENDIF

   IF !ISCHARACTER(cColorNorm) .OR. EMPTY(cColorNorm)
      cColorNorm := "W+/R" // first pair color (Box line and Text)
      cColorHigh := "W+/B" // second pair color (Options buttons)
   ELSE

      // NOTE: Clipper Alert does not handle second color pair properly.
      //       If we inform the second color pair, xHarbour alert will consider it.
      //       if we not inform the second color pair, then xHarbour alert will behave
      //       like Clipper.  2004/Sep/16 - Eduardo Fernandes <modalsist>

      cColor11 := cColor12 := cColor21 := cColor22 := ""
      HB_SYMBOL_UNUSED(cColor11)
      HB_SYMBOL_UNUSED(cColor12)
      HB_SYMBOL_UNUSED(cColor21)
      HB_SYMBOL_UNUSED(cColor22)

      cColorStr := AllTrim(StrTran(cColorNorm, " ", ""))
      nCommaSep := At(",", cColorStr)

      IF nCommaSep > 0 // exist more than one color pair.
         cColorPair1 := SubStr(cColorStr, 1, nCommaSep - 1)
         cColorPair2 := SubStr(cColorStr, nCommaSep + 1)
      ELSE
         cColorPair1 := cColorStr
         cColorPair2 := ""
      ENDIF

      nSlash := At("/", cColorPair1)

      IF nSlash > 1
         cColor11 := SubStr(cColorPair1, 1, nSlash - 1)
         cColor12 := SubStr(cColorPair1, nSlash + 1)
      ELSE
         cColor11 := cColorPair1
         cColor12 := "R"
      ENDIF

      IF ColorValid(cColor11) .AND. ColorValid(cColor12)

        // if color pair is passed in numeric format, then we need to convert for
        // letter format to avoid blinking in some circumstances.
        IF IsDigit(cColor11)
           cColor11 := COLORLETTER(cColor11)
        ENDIF

        cColorNorm := cColor11

        IF !Empty(cColor12)

            IF IsDigit(cColor12)
               cColor12 := COLORLETTER(cColor12)
            ENDIF

            cColorNorm := cColor11 + "/" + cColor12

        ENDIF

      ELSE
         cColor11 := "W+"
         cColor12 := "R"
         cColorNorm := cColor11 + "/" + cColor12
      ENDIF


      // if second color pair exist, then xHarbour alert will handle properly.
      IF !Empty(cColorPair2)

         nSlash := At("/", cColorPair2)

         IF nSlash > 1
            cColor21 := SubStr(cColorPair2, 1, nSlash - 1)
            cColor22 := SubStr(cColorPair2, nSlash + 1)
         ELSE
            cColor21 := cColorPair2
            cColor22 := "B"
         ENDIF

         IF ColorValid(cColor21) .AND. ColorValid(cColor22)

            IF IsDigit(cColor21)
               cColor21 := COLORLETTER(cColor21)
            ENDIF

            cColorHigh := cColor21

            IF !Empty(cColor22)

                IF IsDigit(cColor22)
                   cColor22 := COLORLETTER(cColor22)
                ENDIF

                // extracting color attributes from background color.
                cColor22 := StrTran(cColor22, "+", "")
                cColor22 := StrTran(cColor22, "*", "")
                cColorHigh := cColor21 + "/" + cColor22

            ENDIF

         ELSE
            cColorHigh := "W+/B"
         ENDIF

      ELSE // if does not exist the second color pair, xHarbour alert will behave like Clipper
         IF Empty(cColor11) .OR. Empty(cColor12)
            cColor11 := "B"
            cColor12 := "W+"
         ELSE
            cColor11 := StrTran(cColor11, "+", "")
            cColor11 := StrTran(cColor11, "*", "")
         ENDIF
         cColorHigh := cColor12 + "/" + cColor11
      ENDIF

   ENDIF

   IF nDelay == NIL
      nDelay := 0
   ENDIF

   // The longest line
   nWidth := 0
   AEval(aSay, {|x|nWidth := Max(Len(x), nWidth)})

   // Cleanup the button array
   aOptionsOK := {}
   For Each cEval In aOptions
      IF ISCHARACTER(cEval) .AND. !Empty(cEval)
         AAdd(aOptionsOK, cEval)
      ENDIF
   Next

   IF Len(aOptionsOK) == 0
      aOptionsOK := {"Ok"}
#ifdef HB_C52_STRICT
   // NOTE: Clipper allows only four options [vszakats]
   ELSEIF Len(aOptionsOK) > 4
      ASize(aOptionsOK, 4)
#endif
   ENDIF

   // Total width of the botton line (the one with choices)
   nOpWidth := 0
   AEval(aOptionsOK, {|x|nOpWidth += Len(x) + 4})

   // what's wider ?
   nWidth := Max(nWidth + 2 + IIf(Len(aSay) == 1, 4, 0), nOpWidth + 2)

   // box coordinates
   nInitRow := Int(((MaxRow() - (Len(aSay) + 4)) / 2) + .5)
   nInitCol := Int(((MaxCol() - (nWidth + 2)) / 2) + .5)

   // detect prompts positions
   aPos := {}
   aHotkey := {}
   nCurrent := nInitCol + Int((nWidth - nOpWidth) / 2) + 2
   AEval(aOptionsOK, {|x|AAdd(aPos, nCurrent), AAdd(aHotKey, Upper(Left(x, 1))), nCurrent += Len(x) + 4})

   nChoice := 1

   IF lConsole

      nCount := Len(aSay)
      For Each cEval In aSay
         OutStd(cEval)
         IF SR_ENUMINDEX(cEval) < nCount
            OutStd(hb_OSNewLine())
         ENDIF
      Next

      OutStd(" (")
      nCount := Len(aOptionsOK)
      For Each cEval In aOptionsOK
         OutStd(cEval)
         IF SR_ENUMINDEX(cEval) < nCount
            OutStd(", ")
         ENDIF
      Next
      OutStd(") ")

      // choice loop
      lWhile := .T.
      Do While lWhile

         nKey := Inkey(nDelay, INKEY_ALL)

         Switch nKey
         Case 0
            lWhile := .F.
            Exit
         Case K_ESC
            nChoice := 0
            lWhile := .F.
            Exit
         SR_OTHERWISE
            IF Upper(Chr(nKey)) $ aHotkey
               nChoice := AScan(aHotkey, {|x|x == Upper(Chr(nKey))})
               lWhile := .F.
            ENDIF
         EndSwitch

      EndDo

      OutStd(Chr(nKey))

   ELSE

      // PreExt
      nCount := nOldDispCount := DispCount()

      Do While nCount-- != 0
         DispEnd()
      EndDo

      // save status
      nOldRow := Row()
      nOldCol := Col()
      nOldCursor := SetCursor(SC_NONE)
      cOldScreen := SaveScreen(nInitRow, nInitCol, nInitRow + Len(aSay) + 3, nInitCol + nWidth + 1)

      // draw box
      DispBox(nInitRow, nInitCol, nInitRow + Len(aSay) + 3, nInitCol + nWidth + 1, B_SINGLE + " ", cColorNorm)

      For Each cEval In aSay
         DispOutAt(nInitRow + SR_ENUMINDEX(cEval), nInitCol + 1 + Int(((nWidth - Len(cEval)) / 2) + .5), cEval, cColorNorm)
      Next

      // choice loop
      lWhile := .T.
      Do While lWhile

         nCount := Len(aSay)
         For Each cEval In aOptionsOK
            DispOutAt(nInitRow + nCount + 2, aPos[SR_ENUMINDEX(cEval)], " " + cEval + " ", cColorNorm)
         Next
         DispOutAt(nInitRow + nCount + 2, aPos[nChoice], " " + aOptionsOK[nChoice] + " ", cColorHigh)

         nKey := Inkey(nDelay, INKEY_ALL)

         Switch nKey
         Case K_ENTER
         Case K_SPACE
         Case 0
            lWhile := .F.
            Exit
         Case K_ESC
            nChoice := 0
            lWhile := .F.
            Exit
#ifdef HB_COMPAT_C53
         Case K_LBUTTONDOWN
            nMRow := MRow()
            nMCol := MCol()
            nPos := 0
            nCount := Len(aSay)
            For Each cEval In aOptionsOK
               IF nMRow == nInitRow + nCount + 2 .AND. ;
                  INRANGE(aPos[SR_ENUMINDEX(cEval)], nMCol, aPos[SR_ENUMINDEX(cEval)] + Len(cEval) + 2 - 1)
                  nPos := SR_ENUMINDEX(cEval)
                  Exit
               ENDIF
            Next
            IF nPos > 0
               nChoice := nPos
               lWhile := .F.
            ENDIF
            Exit
#endif
         Case K_LEFT
         Case K_SH_TAB
            IF Len(aOptionsOK) > 1
               nChoice--
               IF nChoice == 0
                  nChoice := Len(aOptionsOK)
               ENDIF
               nDelay := 0
            ENDIF
            Exit
         Case K_RIGHT
         Case K_TAB
            IF Len(aOptionsOK) > 1
               nChoice++
               IF nChoice > Len(aOptionsOK)
                  nChoice := 1
               ENDIF
               nDelay := 0
            ENDIF
            Exit
         SR_OTHERWISE
            IF Upper(Chr(nKey)) $ aHotkey
               nChoice := AScan(aHotkey, {|x|x == Upper(Chr(nKey))})
               lWhile := .F.
            ENDIF
         EndSwitch

      EndDo

      // Restore status
      RestScreen(nInitRow, nInitCol, nInitRow + Len(aSay) + 3, nInitCol + nWidth + 1, cOldScreen)
      SetCursor(nOldCursor)
      SetPos(nOldRow, nOldCol)

      // PostExt
      Do While nOldDispCount-- != 0
         DispBegin()
      EndDo

   ENDIF

Return nChoice

//-----------------------------------//
// 2004/Setp/15 - Eduardo Fernandes
// Convert number color format to character color format.
Static Function COLORLETTER(cColor)

   Local nColor

  IF !IsCharacter(cColor)
     cColor := ""
  ENDIF

  cColor := StrTran(cColor, " ", "")
  cColor := StrTran(cColor, "*", "")
  cColor := StrTran(cColor, "+", "")

  nColor := Abs(Val(cColor))

  Switch nColor
  Case 0  ; cColor := "N"   ; Exit
  Case 1  ; cColor := "B"   ; Exit
  Case 2  ; cColor := "G"   ; Exit
  Case 3  ; cColor := "BG"  ; Exit
  Case 4  ; cColor := "R"   ; Exit
  Case 5  ; cColor := "RB"  ; Exit
  Case 6  ; cColor := "GR"  ; Exit
  Case 7  ; cColor := "W"   ; Exit
  Case 8  ; cColor := "N+"  ; Exit
  Case 9  ; cColor := "B+"  ; Exit
  Case 10 ; cColor := "G+"  ; Exit
  Case 11 ; cColor := "BG+" ; Exit
  Case 12 ; cColor := "R+"  ; Exit
  Case 13 ; cColor := "RB+" ; Exit
  Case 14 ; cColor := "GR+" ; Exit
  Case 15 ; cColor := "W+"  ; Exit
  SR_OTHERWISE
     cColor := "W+" // 15 is the max.
  EndSwitch

Return cColor

//-----------------------------------//
// 2004/Setp/15 - Eduardo Fernandes
// Test vality of the color string
Static Function COLORVALID(cColor)

   IF !IsCharacter(cColor)
      Return .F.
   ENDIF

   cColor := StrTran(cColor, " ", "")
   cColor := StrTran(cColor, "*", "")
   cColor := StrTran(cColor, "+", "")
   cColor := Upper(cColor)

   IF cColor == "0"  .OR. ;
      cColor == "1"  .OR. ;
      cColor == "2"  .OR. ;
      cColor == "3"  .OR. ;
      cColor == "4"  .OR. ;
      cColor == "5"  .OR. ;
      cColor == "6"  .OR. ;
      cColor == "7"  .OR. ;
      cColor == "8"  .OR. ;
      cColor == "9"  .OR. ;
      cColor == "10" .OR. ;
      cColor == "11" .OR. ;
      cColor == "12" .OR. ;
      cColor == "13" .OR. ;
      cColor == "14" .OR. ;
      cColor == "15" .OR. ;
      cColor == "B"  .OR. ;
      cColor == "BG" .OR. ;
      cColor == "G"  .OR. ;
      cColor == "GR" .OR. ;
      cColor == "N"  .OR. ;
      cColor == "R"  .OR. ;
      cColor == "RB" .OR. ;
      cColor == "W"

      Return .T.

   ENDIF

Return .F.

#PRAGMA BEGINDUMP

#include "sqlrddpp.h"
#include "compat.h"
#include <hbapi.h>
#include <hbapifs.h>
#include <hbapiitm.h>

#ifndef HB_PATH_MAX
#define HB_PATH_MAX   264 // with trailing 0 byte
#endif

// TODO: Xbase++ has an extension where the second parameter can specify
//       the required attribute.

HB_FUNC(SR_PHFILE)
{
   PHB_ITEM pFile = hb_param(1, HB_IT_STRING);
   hb_retl((pFile && hb_itemGetCLen(pFile) < HB_PATH_MAX - 1) ? hb_spFile(hb_itemGetCPtr(pFile), SR_NULLPTR) : HB_FALSE);
}

#PRAGMA ENDDUMP

FUNCTION sr_AddToFilter(nRecNo)

   Local oWA

   IF IS_SQLRDD
      oWA := (Select())->(dbInfo(DBI_INTERNAL_OBJECT))
      IF !Empty(oWA:cFilter)
         AAdd(oWA:aRecnoFilter, nRecno)
         oWA:Refresh()
      ENDIF
   ENDIF

Return NIL

FUNCTION sr_clearFilter()

   Local oWa

   IF IS_SQLRDD
      oWA := (Select())->(dbInfo(DBI_INTERNAL_OBJECT))
      IF !Empty(oWA:cFilter)
         oWA:aRecnoFilter := {}
         oWA:Refresh()
      ENDIF
   ENDIF

Return NIL

FUNCTION SR_SetFieldDefault(cTable, cField, cDefault)

   Local oCnn
   Local cSql := "ALTER TABLE " + cTable + " ALTER COLUMN " + cField + " SET DEFAULT "

   oCnn := SR_GetConnection()
   IF HB_IsNumeric(cDefault)
      cSql += AllTrim(Str(cDefault))
   ELSEIF HB_IsString(cDefault)
      IF Empty(cDefault)
         cSql += "''"
      ELSE
         cSql += "'" + cDefault + "'"
      ENDIF
   ENDIF
   IF oCnn:nSystemId == SQLRDD_RDBMS_POSTGR
      oCnn:Exec(cSql, , .F.)
      oCnn:Commit()
   ENDIF

Return NIL

FUNCTION SR_Deserialize1(cSerial, nMaxLen, lRecursive, aObj, aHash, aArray, aBlock)
Return HB_Deserialize(cSerial, nMaxLen, lRecursive, aObj, aHash, aArray, aBlock)

//----------------------------------------------------------------------------//
// Get/Set s_lPostgreSQLEscapeString
//----------------------------------------------------------------------------//

FUNCTION SR_GetPostgreSQLEscapeString()
Return s_lPostgreSQLEscapeString

FUNCTION SR_SetPostgreSQLEscapeString(l)
   s_lPostgreSQLEscapeString := l
Return NIL

//----------------------------------------------------------------------------//
