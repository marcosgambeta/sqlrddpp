// TODO: add copyright here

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

REQUEST ADS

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
#include <hbclass.ch>

#include "sqlrdd.ch"
#include "sqlodbc.ch"
#include "ads.ch"

Static s_aOraclipHash := hb_hash()
Static s_aOraClipCursors := hb_hash()
Static s_nIdCursor := 1
Static s_hplVars := {}
Static s_nlasterror := 0
Static s_lReleaseBind := .F.
Static s_aDestroyFiles := {} // not used

FUNCTION OraExecSql(n, c, adata)

   Local cbind
   Local i

   IF aData != NIL .AND. HB_IsArray(adata)
      For i := Len(aData) To 1 Step -1
         cBind := ":" + AllTrim(Str(i))
         c := StrTran(c, cBind, sr_cdbvalue(adata[i]))
      Next i
   ENDIF

Return SR_GetConnection():Exec(c, , .F.)

FUNCTION cssel1(n, aret, csql, adata)
Return OraSel1(n, @aret, csql, adata)

FUNCTION OraSeek(nCursor, aData, cTable, cWhere, aVarSust)

   Local cSql := "select * from " + cTable
   Local nRet

   IF !Empty(cWhere)
      cSql += " where " + cWhere
   ENDIF
   s_aOraClipCursors[nCursor]["oraseek"] := .T.
   nRet := OraSel1(nCursor, @aData, csql, aVarSust)

Return nret

FUNCTION OraSel1(n, aret, csql, adata)

   Local oSql := SR_GetConnection()
   Local nError
   Local i
   Local cBind := ""
   Local aTemp := {}
   Local aDataRet
   Local cursor
   Local lRowId := .F.
   Local cTmpFile
   Local nArea := SelecT()
   Local aDb
   Local aTmp
   Local ncount := 0

   SET SERVER LOCAL
   SR_SetRDDTemp("ADT")
   closecursor(n)
   s_aOraClipCursors[n]["cursoropen"] := .F.
   IF adata == NIL

      IF "ROWID" $ csql
         s_aOraClipCursors[n]["data"] := {}
         nError := SR_GetConnection():Exec(csql, , .T., @aret)
         lRowId := .T.
      ELSE
         nError := ExecuteSql(csql, @cursor, n) // SR_GetConnection():Exec(csql, , .T., @aret)
         // s_aOraClipCursors[n]["ret"] := s_aOraClipCursors[n]["data"]
      ENDIF

      IF nError == 0
         s_aOraClipCursors[n]["cursoropen"] := .T.
         s_aOraClipCursors[n]["cursor"] := cursor
         s_aOraClipCursors[n]["start"] := 1
         s_aOraClipCursors[n]["len"] := 0
         s_aOraClipCursors[n]["curpos"] := 1
         s_aOraClipCursors[n]["error"] := 0
         s_aOraClipCursors[n]["nrowread"] := -1
         s_aOraClipCursors[n]["lastsql"] := cSql
         s_aOraClipCursors[n]["rowaffected"] := GETAFFECTROWS(SR_GetConnection():hdbc)
         IF !lRowid
            s_aOraClipCursors[n]["aFields"] := SR_GetConnection():IniFields(.F.) //aFields
            s_aOraClipCursors[n]["data"] := {}
            s_aOraClipCursors[n]["completed"] := .F.
            s_aOraClipCursors[n]["eof"] := .F.

            For Each atmp In s_aOraClipCursors[n]["aFields"]
#if 0
               IF "TO_CHAR(" $ Upper(atmp[1])
                  atmp[1] := SubStr(atmp[1], At("TO_DATE(", Upper(atmp[1])) + 9)
                  atmp[1] := SubStr(atmp[1], 1, At(",", Upper(atmp[1])) - 1)
               ENDIF
               IF "DECODE(" $ Upper(atmp[1])
                  atmp[1] := SubStr(atmp[1], At("DECODE(", Upper(atmp[1])) + 8)
                  atmp[1] := SubStr(atmp[1], 1, At(",", Upper(atmp[1])) - 1)
               ENDIF
#endif
               atmp[1] := "fld" + StrZero(ncount++, 5)
            Next

            FClose(HB_FTEMPCREATE(".", "tmp", , @cTmpFile))
            s_aOraClipCursors[n]["aliastmp"] := StrTran(StrTran(cTmpFile, ".", ""), "\", "")
            IF File(StrTran(cTmpfile, ".\", ""))
               FErase(StrTran(cTmpfile, ".\", ""))
            ENDIF
            IF File(cTmpfile)
               FErase(cTmpfile)
            ENDIF
            s_aOraClipCursors[n]["tmpfile"] := cTmpFile
            DBCreate(cTmpFile, SR_AdjustNum(s_aOraClipCursors[n]["aFields"]), SR_SetRDDTemp())
            DBUseArea(.T., SR_SetRDDTemp(), cTmpFile, s_aOraClipCursors[n]["aliastmp"])
            cTmpFile := StrTran(cTmpfile, ".\", "")
            OraFetch(n)
            aRet := s_aOraClipCursors[n]["data"]

            s_nlasterror := 0
         ELSE
            IF Len(aRet) >= 1
               s_aOraClipCursors[n]["data"] := aret[1]
               aret := AClone(s_aOraClipCursors[n]["data"])
            ENDIF
            s_aOraClipCursors[n]["completed"] := .F.
            s_aOraClipCursors[n]["eof"] := .F.
            s_nlasterror := 0
         ENDIF
#if 0
         IF Len(aRet) >= 1
            aDataRet := aRet[1]
            aret := AClone(aDataRet)
         ENDIF
#endif
      ELSE
         s_aOraClipCursors[n]["eof"] := .T.
         s_aOraClipCursors[n]["error"] := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
         s_aOraClipCursors[n]["lastsql"] := ""
         s_aOraClipCursors[n]["rowaffected"] := 0
         s_nlasterror := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
         s_aOraClipCursors[n]["aFields"] := {}
      ENDIF
      IF nArea > 0
         Select(nArea)
      ENDIF
      Return nError

   ENDIF

   For i := 1 To Len(aData)
      cBind := ":" + AllTrim(Str(i))
      cSql := StrTran(cSql, cBind, sr_cdbvalue(adata[i]))
   Next i
   //nError := SR_GetConnection():Exec(csql, , .T., @aret)
   IF "ROWID" $ csql
      s_aOraClipCursors[n]["data"] := {}
      nError := SR_GetConnection():Exec(csql, , .T., @aret)
      lRowId := .T.
   ELSE
      nError := ExecuteSql(csql, @cursor, n) // SR_GetConnection():Exec(csql, , .T., @aret)
   ENDIF

   //s_aOraClipCursors[n]["ret"] := AClone(aret)
   IF nError == 0
      s_aOraClipCursors[n]["cursoropen"] := .T.
      s_aOraClipCursors[n]["cursor"] := cursor
      s_aOraClipCursors[n]["start"] := 1
      s_aOraClipCursors[n]["len"] := 0
      s_aOraClipCursors[n]["curpos"] := 0
      s_aOraClipCursors[n]["error"] := 0
      s_aOraClipCursors[n]["nrowread"] := -1
      s_aOraClipCursors[n]["lastsql"] := cSql
      s_aOraClipCursors[n]["rowaffected"] := GETAFFECTROWS(SR_GetConnection():hdbc)
      IF !lRowid
         s_aOraClipCursors[n]["aFields"] :=  SR_GetConnection():IniFields(.F.) //aFields
         s_aOraClipCursors[n]["completed"] := .F.
         s_aOraClipCursors[n]["eof"] := .F.
         s_nlasterror := 0
         FClose(HB_FTEMPCREATE(".", "tmp", , @cTmpFile))
         s_aOraClipCursors[n]["aliastmp"] := StrTran(StrTran(cTmpFile, ".", ""), "\", "")
         IF File(StrTran(cTmpfile, ".\", ""))
            FErase(StrTran(cTmpfile, ".\", ""))
         ENDIF
         IF File(cTmpfile)
            FErase(cTmpfile)
         ENDIF
         For Each atmp In s_aOraClipCursors[n]["aFields"]
#if 0
            IF "TO_CHAR(" $ atmp[1]
               atmp[1] := SubStr(atmp[1], At("TO_DATE(", Upper(atmp[1])) + 9)
               atmp[1] := SubStr(atmp[1], 1, At(",", Upper(atmp[1])) - 1)
            ENDIF
            IF "DECODE(" $ Upper(atmp[1])
               atmp[1] := SubStr(atmp[1], At("DECODE(", Upper(atmp[1])) + 8)
               atmp[1] := SubStr(atmp[1], 1, At(",", Upper(atmp[1])) - 1)
            ENDIF
#endif
            atmp[1] := "fld" + StrZero(ncount++, 5)
         Next

         s_aOraClipCursors[n]["tmpfile"] := cTmpFile
         DBCreate(cTmpFile, SR_AdjustNum(s_aOraClipCursors[n]["aFields"]), SR_SetRDDTemp())
         DBUseArea(.T., SR_SetRDDTemp(), cTmpFile, s_aOraClipCursors[n]["aliastmp"])
         cTmpFile := StrTran(cTmpfile, ".\", "")
         orafetch(n)
         aret := s_aOraClipCursors[n]["data"]
      ELSE
         IF Len(aRet) >= 1
            s_aOraClipCursors[n]["data"] := aret[1]
            aret := AClone(s_aOraClipCursors[n]["data"])
         ENDIF
         s_aOraClipCursors[n]["completed"] := .F.
         s_aOraClipCursors[n]["eof"] := .F.
         s_nlasterror := 0
      ENDIF
   ELSE
      s_aOraClipCursors[n]["eof"] := .T.
      s_aOraClipCursors[n]["error"] := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
      s_aOraClipCursors[n]["lastsql"] := ""
      s_aOraClipCursors[n]["rowaffected"] := 0
      s_aOraClipCursors[n]["aFields"] := {}
      s_nlasterror := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
   ENDIF
   IF nArea > 0
      Select(nArea)
   ENDIF

Return nError

FUNCTION orafound(n)

   Local lret := .F.

   IF s_aOraClipCursors[n]["oraseek"]
      lret := !s_aOraClipCursors[n]["eof"]
      s_aOraClipCursors[n]["eof"] := .F.
      s_aOraClipCursors[n]["oraseek"] := .F.
      Return lret
   ENDIF
   IF s_aOraClipCursors[n]["eof"] .AND. s_aOraClipCursors[n]["completed"]
      Return .F.
   ENDIF

Return Len(s_aOraClipCursors[n]["data"]) > 0

FUNCTION OraDelete(nCursor2, cTabOrgMat, cwhere, adata)

   Local csql := "delete from " + cTabOrgMat
   Local i
   Local oSql := SR_GetConnection()
   Local nError
   Local e
   Local cBind

   IF PCount() == 3
      cSql +=  " where " +  cwhere
   ELSEIF PCount() == 4
      For i := 1 To Len(aData)
         cBind := ":" + AllTrim(Str(i))
         cwhere := StrTran(cwhere, cBind, sr_cdbvalue(adata[i]))
      Next i
      cSql += " where " +  cwhere
   ENDIF
   nError := SR_GetConnection():Exec(csql, , .F.)
   IF nError == 0
      s_aOraClipCursors[nCursor2]["error"] := 0
      s_aOraClipCursors[nCursor2]["lastsql"] := cSql
      s_aOraClipCursors[ncursor2]["rowaffected"] := GETAFFECTROWS(SR_GetConnection():hdbc)
      s_nlasterror := 0
   ELSE
      s_aOraClipCursors[nCursor2]["error"] := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
      s_aOraClipCursors[nCursor2]["lastsql"] := ""
      s_aOraClipCursors[ncursor2]["rowaffected"] := 0
      s_nlasterror := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
   ENDIF

Return nError

FUNCTION OraCommit()
   sr_committransaction()
Return  0

FUNCTION OraBegin()
   sr_begintransaction()
Return  0

FUNCTION OraRollBack()
   sr_rollbacktransaction()
Return  0

FUNCTION OraErrMsg()

   Local c
   Local e

   BEGIN SEQUENCE WITH __BreakBlock()
      c := SQLO_GETERRORDESCR(SR_GetConnection():hDBC)
   RECOVER USING e
      c := "usuario nao conectado"
   END SEQUENCE

Return c

FUNCTION OraUpdate(nCursor, cTabAutos, aCols, aDadosAlt, cWhere, aChave)

   Local csql := "update " +  cTabAutos + " set "
   Local n
   Local i
   Local e
   Local oSql := SR_GetConnection()
   Local nError
   Local cbind
   Local nPos

   nPos := AScan(acols,{|x|Upper(x) == "ROWID"})
   For n := 1 To Len(aDadosAlt)
      IF nPos >0
         IF nPos != n
            cSql += acols[n ] + "=" + sr_cdbvalue(aDadosAlt[n]) + ","
         ENDIF
      ELSE
         cSql += acols[n ] + "=" + sr_cdbvalue(aDadosAlt[n]) + ","
      ENDIF
   Next n
   cSql := SubStr(csql, 1, Len(csql) - 1)

   IF PCount() == 5
      csql +=  " where " +  cwhere
   ELSEIF PCount() == 6
      For i := Len(aChave) To 1 Step -1
         cBind := ":" + AllTrim(Str(i))
         cwhere := StrTran(cwhere, cBind, sr_cdbvalue(aChave[i]))
      Next i
      cSql += " where " +  cwhere
   ENDIF
   BEGIN SEQUENCE WITH __BreakBlock()
      nError := SR_GetConnection():Exec(csql, , .F.)
      s_aOraClipCursors[nCursor]["error"] := 0
      s_aOraClipCursors[nCursor]["lastsql"] := cSql
      s_aOraClipCursors[ncursor]["rowaffected"] := GETAFFECTROWS(SR_GetConnection():hdbc)
      s_aOraClipCursors[ncursor]["cwhere"] := cwhere
      s_nlasterror := 0
   RECOVER USING e
      nerror := -1
      s_aOraClipCursors[nCursor]["error"] := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
      s_aOraClipCursors[nCursor]["lastsql"] := ""
      s_aOraClipCursors[ncursor]["rowaffected"] := 0
      s_nlasterror := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
   END SEQUENCE

Return nError

FUNCTION OraOpen(n, ncursor)

   nCursor := s_nIdCursor
   s_aOraclipHash[n] := hb_hash()
   s_aOraclipHash[n][s_nIdCursor] := hb_hash()
   s_aOraClipCursors[s_nIdCursor] := hb_hash()
   s_aOraClipCursors[s_nIdCursor]["oraseek"] := .F.
   s_aOraClipCursors[s_nIdCursor]["cursoropen"] := .F.
   ++s_nIdCursor

Return 0

FUNCTION cslogon(cCnxName, cUser, cPwd, cAlias, nCnxType)
Return OraLogon(cCnxName, cUser, cPwd, cAlias, nCnxType)

FUNCTION ocInitialize(cConexion, cUsuario, cPassword, cAlias)
Return OraLogon(cConexion, cUsuario, cPassword , cAlias )

FUNCTION OraLogon(cCnxName, cUser, cPwd, cAlias, nCnxType)

   Local cString
   Local nRet

   cString := "UID=" + cUSer + ";PWD=" + cPwd
   IF !Empty(cAlias)
      cString += ";TNS=" + cAlias
   ENDIF
   nRet := sr_addconnection(CONNECT_ORACLE, cstring)

   IF nRet > 0
      s_aOraclipHash[cCnxName] := hb_hash()
      s_aOraclipHash[cCnxName]["nRet"] := nRet
      s_aOraclipHash[cCnxName]["alias"] := cAlias
      s_aOraclipHash[cCnxName]["time"] := DToC(Date()) + "-" + Time()
      s_aOraclipHash[cCnxName]["user"] := cUSer
      s_aOraclipHash[cCnxName]["pwd"] := cPwd
   ENDIF

Return IIf(nRet > 0, 0, nret)

FUNCTION cslogoff(cCnxName)
Return OraLogoff(cCnxName)

FUNCTION OraLogoff(cCnxName)

   Local e
   Local hData

   BEGIN SEQUENCE WITH __BreakBlock()
      hData := s_aOraclipHash[cCnxName]
      IF !Empty(hdata)
         sr_endconnection(hData["nRet"])
         s_aOraclipHash[cCnxName]["nRet"] := NIL
      ENDIF
   RECOVER USING e
      sr_endconnection()
   END SEQUENCE

Return NIL

FUNCTION oraalias(cCnxName)
Return s_aOraclipHash[cCnxName]["alias"]

FUNCTION oralogtime(cCnxName)
Return s_aOraclipHash[cCnxName]["time"]

FUNCTION orauser(ccnxname)
Return s_aOraclipHash[cCnxName]["user"]

FUNCTION orapwd(ccnxname)
Return s_aOraclipHash[cCnxName]["pwd"]

FUNCTION oraintrans(ccnxname)
Return SR_TransactionCount(s_aOraclipHash[cCnxName]["nRet"])

FUNCTION csskip(n, aData, nPos)
Return oraskip(n, @aData, nPos)

//Alteracao
FUNCTION oraskip(n, aData, nPos)

   Local i
   Local lPrimeiro := .T.

   DEFAULT nPos TO 1

   IF nPos > 0
      IF s_aOraClipCursors[n]["curpos"] == 0
         s_aOraClipCursors[n]["curpos"] := 1
      ENDIF
      For i := 1 To nPos
         s_aOraClipCursors[n]["curpos"]++
         OraFetch(n)
      Next i

      //IF s_aOraClipCursors[n]["curpos"]+1 <= s_aOraClipCursors[n]["len"]
      s_aOraClipCursors[n]["curpos"]++
      //aData := s_aOraClipCursors[n]["ret"][s_aOraClipCursors[n]["curpos"]]
      aData := s_aOraClipCursors[n]["data"]
      //ENDIF
   ELSE
      For i := nPos To 1 Step -1
         s_aOraClipCursors[n]["curpos"]--
      Next i

      IF s_aOraClipCursors[n]["curpos"]-1 >= s_aOraClipCursors[n]["start"]
         OraFetch(n)
         //aData := s_aOraClipCursors[n]["ret"][s_aOraClipCursors[n]["curpos"]]
         aData := s_aOraClipCursors[n]["data"]
      ENDIF

   ENDIF

Return 0

FUNCTION cseof(n)
Return oraeof(n)

FUNCTION oraeof(n)

   Local lreturn := .F.
   Local i

   IF s_aOraClipCursors[n]["completed"]
      lreturn := .T. // (s_aOraClipCursors[n]["aliastmp"])->(Eof())
   ELSE
      IF !s_aOraClipCursors[n]["completed"] .AND. s_aOraClipCursors[n]["eof"]
         lreturn := .T.
      ELSE
         lreturn := .F.
      ENDIF
   ENDIF

   IF lReturn
      For i := 1 To Len(s_aOraClipCursors[n]["data"])
         s_aOraClipCursors[n]["data"][i] := GerGhost(s_aOraClipCursors[n]["data"][i])
      Next i
   ENDIF

Return lreturn

//Return s_aOraClipCursors[n]["curpos"] >= s_aOraClipCursors[n]["len"]

FUNCTION csbof(n)
Return orabof(n)

FUNCTION orabof(n)
Return s_aOraClipCursors[n]["curpos"] == s_aOraClipCursors[n]["start"]

FUNCTION orazap(n)
Return NIL

FUNCTION orastruct(n, ctable)

   Local aStru
   Local csql := "select * from " + ctable + " where 1 == 1"

   USE (csql) NEW VIA "SQLRDD" ALIAS "ZZZZZZZZZZ"
   aStru := zzzzzzzzzz->(DBStruct())
   zzzzzzzzzz->(DBCloseArea())

Return astru

FUNCTION OraSetPwd(nCursor, cUser, cPassword)

   Local cSql := "alter user " + cUser + " identified by " + cPassword
   Local nRet
   Local e

   nRet := SR_GetConnection():Exec(cSql, , .F.)

Return nRet

FUNCTION OraSingle(n, csql, adata)

   Local oSql := SR_GetConnection()
   Local nError
   Local aRet := {}
   Local i
   Local e
   Local cBind

   IF adata == NIL
      nError := SR_GetConnection():Exec(csql, , .T., @aret)
      IF nError == 0
         s_aOraClipCursors[n]["error"] := 0
         s_aOraClipCursors[n]["lastsql"] := cSql
         s_aOraClipCursors[n]["rowaffected"] := GETAFFECTROWS(SR_GetConnection():hdbc)
         s_nlasterror := 0
         s_aOraClipCursors[n]["aFields"] := SR_GetConnection():aFields
         IF Len(aret) == 1
            IF Len(aRet[1]) == 1
               Return aret[1, 1]
            ELSE
               Return aret[1]
            ENDIF
         ENDIF

      ELSE
         s_aOraClipCursors[n]["error"] := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
         s_nlasterror := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
         s_aOraClipCursors[n]["lastsql"] := ""
         s_aOraClipCursors[n]["rowaffected"] := 0
         s_aOraClipCursors[n]["aFields"] := {}
      ENDIF
      Return aret

   ENDIF

   For i := 1 To Len(aData)
      cBind := ":" + AllTrim(Str(i))
      cSql := StrTran(cSql, cBind, sr_cdbvalue(adata[i]))
   Next i

   BEGIN SEQUENCE WITH __BreakBlock()
      nError := SR_GetConnection():Exec(csql, , .T., @aret)
   RECOVER USING e
      nerror := -1
   END SEQUENCE

   s_aOraClipCursors[n]["ret"] := aret
   IF nError == 0
      s_aOraClipCursors[n]["start"] := 1
      s_aOraClipCursors[n]["len"] := Len(aret)
      s_aOraClipCursors[n]["curpos"] := 1
      s_aOraClipCursors[n]["error"] := 0
      s_aOraClipCursors[n]["nrowread"] := -1
      s_aOraClipCursors[n]["lastsql"] := cSql
      s_aOraClipCursors[n]["rowaffected"] := GETAFFECTROWS(SR_GetConnection():hdbc)
      s_aOraClipCursors[n]["aFields"] := SR_GetConnection():aFields
      s_nlasterror := 0
   ELSE
      s_aOraClipCursors[n]["error"] := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
      s_nlasterror := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
      s_aOraClipCursors[n]["lastsql"] := ""
      s_aOraClipCursors[n]["rowaffected"] := 0
      s_aOraClipCursors[n]["aFields"] := {}
   ENDIF

Return nError

FUNCTION OraInsert(nCursor, cTable, aCols, aData)

   Local cSql := "insert into " + ctable
   Local cValues := ""
   Local i
   Local nError
   Local e
   Local osql := SR_GetConnection()

   IF Len(acols) > 0
      cSql += "( "

      For i := 1 To Len(acols)
         IF Upper(aCols[i]) == "SR_DELETED"
            cSql += aCols[i] + ","
            cValues += "' ',"
         ELSEIF Upper(aCols[i]) == "ROWID"
         ELSE
            cSql += aCols[i] + ","
            cValues += sr_cdbvalue(aData[i]) + ","
         ENDIF
      Next i

   ENDIF
   IF Len(acols ) == 0 .AND. Len(adata ) > 0
      For i := 1 To Len(aData)
         cValues += sr_cdbvalue(aData[i]) + ","
      Next i
   ENDIF

   IF Len(acols ) > 0
      cSql := SubStr(cSql, 1, Len(cSql)-1) + ") VALUES ("
   ELSE
      csql += " values ( "
   ENDIF
   cValues := SubStr(cValues, 1, Len(cValues)-1) + ")"
   cSql += cValues

   BEGIN SEQUENCE WITH __BreakBlock()
      nError := SR_GetConnection():Exec(csql, , .F.,)
      s_aOraClipCursors[nCursor]["error"] := 0
      s_aOraClipCursors[nCursor]["lastsql"] := cSql
      s_aOraClipCursors[ncursor]["rowaffected"] := GETAFFECTROWS(SR_GetConnection():hdbc)
      s_aOraClipCursors[ncursor]["acols"] := acols
      s_aOraClipCursors[ncursor]["avalues"] := aData
      s_nlasterror := 0
   RECOVER USING e
      nerror := -1
      s_aOraClipCursors[nCursor]["error"] := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
      s_nlasterror := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
      s_aOraClipCursors[nCursor]["lastsql"] := cSql
      s_aOraClipCursors[ncursor]["rowaffected"] := 0
   END SEQUENCE

Return nError

FUNCTION OraCount(nCursor, cTabela, cWhere, aVarSust)

   Local nlen := 0
   Local aRet := {}
   Local nErro
   Local cSql
   Local i
   Local cbind

   IF PCount() < 2
      Return NIL
   ENDIF
   IF PCount() == 2
      cSql := "select count(*) from " +cTabela
   ELSEIF PCount() == 3
      cSql := "select count(*) from " +cTabela + " where " + cwhere
   ELSEIF PCount() == 4
      cSql := "select count(*) from " +cTabela
      For i := 1 To Len(aVarSust)
         cBind := ":" + AllTrim(Str(i))
         cwhere := StrTran(cwhere, cBind, sr_cdbvalue(aVarSust[i]))
      Next i
      cSql += " where " +  cwhere
   ENDIF
   nErro := SR_GetConnection():Exec(cSql, , .T., @aret)
   IF nErro == 0
      s_aOraClipCursors[nCursor]["error"] := 0
      s_aOraClipCursors[nCursor]["lastsql"] := cSql
      //s_aOraClipCursors[ncursor]["rowaffected"] := GETAFFECTROWS(SR_GetConnection():hdbc)
      s_nlasterror := 0
      Return aRet[1, 1]
   ELSE
      s_aOraClipCursors[nCursor]["error"] := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
      s_aOraClipCursors[nCursor]["lastsql"] := cSql
      //s_aOraClipCursors[ncursor]["rowaffected"] := 0
      s_nlasterror := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
   ENDIF

Return 0

FUNCTION oraset()
Return NIL

FUNCTION oraerror(n)

   IF PCount() == 0
      Return s_nlasterror
   ENDIF

Return s_aOraClipCursors[n]["error"]

FUNCTION csSetVar(cVarName, cOraType, nLen, nDec, xInitValue)
Return OraSetVar(cVarName, cOraType, nLen, nDec, xInitValue)

FUNCTION OraSetVar(cVarName, cOraType, nLen, nDec, xInitValue)

   DEFAULT nlen TO 1
   DEFAULT ndec TO 0

   IF s_lReleaseBind
      s_lReleaseBind := .F.
      s_hplvars := {}
   ENDIF
   AAdd(s_hplVars, {Upper(cVarName), Upper(cOraType), nLen + 5, nDec, xInitValue,})

Return NIL

FUNCTION csplsql(nCursor, cPLSQL, aVarSust)
Return OraPLSQL(nCursor, cPLSQL, aVarSust)

FUNCTION OraPLSQL(nCursor, cPLSQL, aVarSust)

   Local cBind
   Local i
   Local aItem
   Local nerror
   Local e
   Local oSql

   s_lReleaseBind := .T.
   IF HB_IsArray(aVarSust)
      For i := Len(aVarSust) To 1 Step -1
         cBind := ":" + AllTrim(Str(i))
         cPLSQL := StrTran(cPLSQL, cBind, sr_cdbvalue(aVarSust[i]))
      Next i
   ENDIF
   IF Len(s_hplVars) > 0
      oSql := SR_GetConnection()
      oracleprePARE(osql:hdbc, cPLSQL)
      oraclebindalloc(oSql:hdbc, Len(s_hplVars))
      For i := 1 To Len(s_hplVars)
         aItem := s_hplVars[i]
         IF aItem[2] == "VARCHAR" .OR. aItem[2] == "CHAR" .OR. aItem[2] == "VARCHAR2"
            OracleinBindParam(oSql:hdbc, i, -1, aItem[3], , aItem[5])
         ELSEIF aItem[2] == "NUMBER"
            IF aItem[4] > 0
               OracleinBindParam(oSql:hdbc, i, 4, 12, , aItem[5])
            ELSE
               OracleinBindParam(oSql:hdbc, i, 2, 12, , aItem[5])
            ENDIF
         ELSEIF aItem[2] == "DATE" .OR. aItem[2] == "DATA"
            OracleinBindParam(oSql:hdbc, i, 8, 12, , aItem[5])
         ENDIF
      Next i
      BEGIN SEQUENCE WITH __BreakBlock()
         nError := OracleExecDir(osql:hDbc)
         s_aOraClipCursors[nCursor]["error"] := nError
         s_aOraClipCursors[nCursor]["lastsql"] := cPlSql
         s_nlasterror := 0
      RECOVER USING e
         nerror := -1
         s_aOraClipCursors[nCursor]["error"] := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
         s_aOraClipCursors[nCursor]["lastsql"] := ""
         s_nlasterror := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
      END SEQUENCE
      IF nerror >= 0
         For i := 1 To Len(s_hplVars)
            s_hplVars[i, 6] := ORACLEGETBINDDATA(osql:hdbc, i)
         Next i
      ENDIF
      ORACLEFREEBIND(osql:hdbc)
   ENDIF

Return nError

FUNCTION csgetvar(c)
Return oragetvar(c)

FUNCTION oragetvar(c)

   Local nPos

   nPos := AScan(s_hplVars, {|x|AllTrim(Upper(x[1])) == AllTrim(Upper(c))})
   IF nPos > 0
      Return s_hplVars[nPos, 6]
   ENDIF
   s_lReleaseBind := .T.

Return ""

FUNCTION oraclose(n)
Return NIL

FUNCTION OraResetBind()

   s_hplVars := {}

Return NIL

FUNCTION OCTBROWSEDB(a, s, d, f)
Return tbrowsedb(a, s, d, f)

FUNCTION csxerror()
Return SR_GetConnection():nretcode

FUNCTION csxerrmsg()
Return SQLO_GETERRORCODE(SR_GetConnection():hDBC)

FUNCTION CSXCLEARFILTER()

   (Alias())->(sr_setfilter())

Return NIL

FUNCTION CSXsetFILTER(a)

   Local cFilter

   IF Len(a) == 1
      (Alias())->(sr_setfilter(a[1]))
   ELSEIF Len(a) == 2
      cFilter := StrTran(a[1], ":1", sr_cdbvalue(a[2]))
      (Alias())->(sr_setfilter(a[1]))
   ENDIF

Return NIL

FUNCTION orarowid()
Return (Alias())->(RecNo())

FUNCTION csxrowid()
Return (Alias())->(RecNo())

FUNCTION csx()
Return NIL

FUNCTION CSOPENTMP(n, ncursor)
Return OraOpentmp(n, @ncursor)

FUNCTION OraOpentmp(n, ncursor)

   nCursor := s_nIdCursor
   s_aOraclipHash[n] := hb_hash()
   s_aOraclipHash[n][s_nIdCursor] := hb_hash()
   s_aOraClipCursors[s_nIdCursor] := hb_hash()
   s_aOraClipCursors[s_nIdCursor]["cursoropen"] := .F.
   ++s_nIdCursor

Return 0

FUNCTION CSCLOSETMP(n)
Return oraclosetmp(n)

FUNCTION oraclosetmp(n)

   closecursor(n)
   hdel(s_aOraClipCursors, n)
   --s_nIdCursor

Return NIL

// culik 8/12/2012 adicionado funcoes nao existente

FUNCTION OraMax(nCursor, cTable, cColumn, cWhere, aVarSust)

   Local nlen := 0
   Local aRet := {}
   Local nErro
   Local cSql
   Local i
   Local cwhere1
   Local cBind

   IF PCount() < 3
      Return NIL
   ENDIF
   cSql := "select max( " +cColumn + " ) from " +cTable

   IF PCount() == 4
      cSql +=  " where " + cwhere
   ELSEIF PCount() == 5
      For i := 1 To Len(aVarSust)
         cBind := ":" + AllTrim(Str(i))
         cwhere := StrTran(cwhere, cBind, sr_cdbvalue(aVarSust[i]))
      Next i
      cSql += " where " +  cwhere
   ENDIF

   nErro := SR_GetConnection():Exec(cSql, , .T., @aret)

   IF nErro == 0
      s_aOraClipCursors[nCursor]["error"] := 0
      s_aOraClipCursors[nCurSor]["lastsql"] := cSql
      s_aOraClipCursors[ncursor]["rowaffected"] := GETAFFECTROWS(SR_GetConnection():hdbc)
      s_nlasterror := 0
      Return aRet[1, 1]
   ELSE
      s_aOraClipCursors[nCursor]["error"] := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
      s_nlasterror := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
      s_aOraClipCursors[nCursor]["lastsql"] := cSql
      s_aOraClipCursors[ncursor]["rowaffected"] := 0
   ENDIF

Return NIL

FUNCTION OraSelect(n, aret, csql, adata, nRows)

   //Local oSql := SR_GetConnection()
   Local nError
   Local i
   Local e
   Local cBind := ""
   Local aTemp := {}
   Local aDataRet := {}
   Local nPosm
   Local cursor

   dEFAULT nRows TO -1
   closecursor(n)
   s_aOraClipCursors[n]["cursoropen"] := .F.
   IF adata == NIL
      //IF nrows > F.
      //ELSE
      //nError := SR_GetConnection():Exec(csql, , .T., @aret)
      //ENDIF
      //comentada linha sandro, desnecessario neste ponto, existe abaixo
      //s_aOraClipCursors[n]["ret"] := aret
      //velho
      nError := ExecuteSql(csql, @cursor, n) // SR_GetConnection():Exec(csql, , .T., @aret)
      IF nError == 0
         s_aOraClipCursors[n]["cursoropen"] := .T.
         s_aOraClipCursors[n]["cursor"] := cursor
         s_aOraClipCursors[n]["start"] := 1
         s_aOraClipCursors[n]["len"] := 0
         s_aOraClipCursors[n]["curpos"] := 1
         s_aOraClipCursors[n]["error"] := 0
         s_aOraClipCursors[n]["nrowread"] := -1
         s_aOraClipCursors[n]["lastsql"] := cSql
         s_aOraClipCursors[n]["rowaffected"] := GETAFFECTROWS(SR_GetConnection():hdbc)
         s_aOraClipCursors[n]["aFields"] := SR_GetConnection():IniFields(.F.) //aFields
         s_aOraClipCursors[n]["data"] := {}
         s_aOraClipCursors[n]["completed"] := .F.
         s_aOraClipCursors[n]["eof"] := .F.
         IF nRows > -1
            For nPos := 1 To nRows
               OraFetchSelect(n)
               IF Len(s_aOraClipCursors[n]["data"]) > 0
                  AAdd(aRet, s_aOraClipCursors[n]["data"])
               ENDIF
            Next nPos
         ELSE
            Do While OraFetchSelect(n) == 0
               AAdd(aRet, s_aOraClipCursors[n]["data"])
            EndDo
         ENDIF

         //IF nError == 0
         //
         //   s_aOraClipCursors[n]["start"] := 1
         //   s_aOraClipCursors[n]["len"] := Len(aret)
         //   s_aOraClipCursors[n]["curpos"] := 0
         //   s_aOraClipCursors[n]["error"] := 0
         //   s_aOraClipCursors[n]["nrowread"] := nRows
         //
         //   s_aOraClipCursors[n]["ret"] := aret
         //   s_aOraClipCursors[n]["lastsql"] := cSql
         //   s_aOraClipCursors[n]["rowaffected"] := GETAFFECTROWS(SR_GetConnection():hdbc)
         //   s_aOraClipCursors[n]["aFields"] := SR_GetConnection():aFields
         //   s_nlasterror := 0
         //   IF nRows > -1
         //      For Each aTemp In aRet
         //         AAdd(aDataRet, aTemp)
         //         IF SR_ENUMINDEX(aTemp) == nRows
         //            Exit
         //         ENDIF
         //      Next
         //      s_aOraClipCursors[n]["curpos"] := Len(aDataRet) + 1
         //      aRet := aDataRet
         //   ENDIF
      ELSE
         s_aOraClipCursors[n]["error"] := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
         s_nlasterror := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
         s_aOraClipCursors[n]["lastsql"] := cSql
         s_aOraClipCursors[n]["rowaffected"] := 0
         s_aOraClipCursors[n]["aFields"] := {}
      ENDIF
      Return nError
   ENDIF

   For i := Len(aData) To 1 Step -1
      cBind := ":" + AllTrim(Str(i))
      cSql := StrTran(cSql, cBind, sr_cdbvalue(adata[i]))
   Next i
   nError := ExecuteSql(csql, @cursor, n) // SR_GetConnection():Exec(csql, , .T., @aret)
   IF nError == 0
      s_aOraClipCursors[n]["cursoropen"] := .T.
      s_aOraClipCursors[n]["cursor"] := cursor
      s_aOraClipCursors[n]["start"] := 1
      s_aOraClipCursors[n]["len"] := 0
      s_aOraClipCursors[n]["curpos"] := 1
      s_aOraClipCursors[n]["error"] := 0
      s_aOraClipCursors[n]["nrowread"] := -1
      s_aOraClipCursors[n]["lastsql"] := cSql
      s_aOraClipCursors[n]["rowaffected"] := GETAFFECTROWS(SR_GetConnection():hdbc)
      s_aOraClipCursors[n]["aFields"] := SR_GetConnection():IniFields(.F.) //aFields
      s_aOraClipCursors[n]["data"] := {}
      s_aOraClipCursors[n]["completed"] := .F.
      s_aOraClipCursors[n]["eof"] := .F.
      IF nRows > -1
         For nPos := 1 To nRows
            OraFetchSelect(n)
            IF Len(s_aOraClipCursors[n]["data"]) > 0
               AAdd(aRet, s_aOraClipCursors[n]["data"])
            ENDIF
         Next nPos
      ELSE
         Do While OraFetchSelect(n) == 0
            AAdd(aRet, s_aOraClipCursors[n]["data"])
         EndDo
      ENDIF

//    nError := SR_GetConnection():Exec(csql, , .T., @aret)
//    s_aOraClipCursors[n]["ret"] := aret
//velho
//    IF nError == 0
//
//       s_aOraClipCursors[n]["start"] := 1
//       s_aOraClipCursors[n]["len"] := Len(aret)
//       s_aOraClipCursors[n]["curpos"] := 0
//       s_aOraClipCursors[n]["error"] := 0
//       s_aOraClipCursors[n]["nrowread"] := nRows
//       s_aOraClipCursors[n]["lastsql"] := cSql
//       s_aOraClipCursors[n]["rowaffected"] := GETAFFECTROWS(SR_GetConnection():hdbc)
//       s_aOraClipCursors[n]["aFields"] := SR_GetConnection():aFields
//       s_nlasterror := 0
//       IF nRows > -1
//          For Each aTemp In aRet
//             AAdd(aDataRet, aTemp)
//             IF SR_ENUMINDEX(aTemp) == nRows
//                Exit
//             ENDIF
//          Next
//          aRet := aDataRet
//          s_aOraClipCursors[n]["curpos"] := Len(aDataRet) + 1
//       ENDIF
//
   ELSE
      s_aOraClipCursors[n]["error"] := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
      s_nlasterror := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
      s_aOraClipCursors[n]["lastsql"] := ""
      s_aOraClipCursors[n]["rowaffected"] := 0
      s_aOraClipCursors[n]["aFields"] := {}
   ENDIF

Return nError

FUNCTION OraUpdIns(nCursor, cTable, aCols, aDataUpd, aDataIns, cWhere, aVarSust)

   Local nRet
   Local nPos
   Local aret

   IF OraCount(nCursor, cTable, cWhere, aVarSust) > 0
      OraUpdate(nCursor, cTable, aCols, aDataUpd, cWhere, aVarSust)
   ELSE
      Return OraInsert(nCursor, cTable, aCols, aDataIns)
   ENDIF

Return nRet

#if 0
FUNCTION OraUpdIns(nCursor, cTable, aCols, aDataUpd, aDataIns, cWhere, aVarSust)

   Local nRet
   Local nPos

   nRet := OraUpdate(nCursor, cTable, aCols, aDataUpd, cWhere, aVarSust)
   IF nRet == -1
      Return OraInsert(nCursor, cTable, aCols, aDataIns)
   ENDIF

Return nRet
#endif

FUNCTION Orasum(nCursor, cTable, cColumn , cWhere , aVarSust)

   Local nlen := 0
   Local aRet := {}
   Local nErro
   Local cSql
   Local cBind
   Local i

   IF PCount() < 3
      Return NIL
   ENDIF
   cSql := "select sum( " +cColumn + " ) from " +cTable

   IF PCount() == 4
      cSql +=  " where " + cwhere
   ELSEIF PCount() == 5
      For i := 1 To Len(aVarSust)
         cBind := ":" + AllTrim(Str(i))
         cwhere := StrTran(cwhere, cBind, sr_cdbvalue(aVarSust[i]))
      Next i
      cSql += " where " +  cwhere
   ENDIF

   nErro := SR_GetConnection():Exec(cSql, , .T., @aret)

   IF nErro == 0
      s_aOraClipCursors[nCursor]["error"] := 0
      s_aOraClipCursors[nCursor]["lastsql"] := cSql
      s_aOraClipCursors[ncursor]["rowaffected"] := GETAFFECTROWS(SR_GetConnection():hdbc)
      s_nlasterror := 0
      Return aRet[1, 1]
   ELSE
      s_aOraClipCursors[nCursor]["error"] := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
      s_aOraClipCursors[nCursor]["lastsql"] := cSql
      s_aOraClipCursors[ncursor]["rowaffected"] := 0
      s_nlasterror := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
   ENDIF

Return NIL

FUNCTION csxBegin()

   Local oCnn

   SR_BeginTransaction()
   oCnn := SR_GetConnection()

Return IIf(oCnn:nTransacCount > 0, 0, -1)

FUNCTION CSXCOMMIT()

   sr_committransaction()

Return 0

FUNCTION CSXROLLBACK()

   sr_rollbacktransaction()

Return 0

FUNCTION CSINTRANS()
Return SR_TransactionCount() > 0

FUNCTION OraSelNext(nCursor, aTableData, nRows)

   Local hData
   Local e
   Local nRet := 0
   Local aRet
   Local aDataRet := {}
   Local nPos
   Local nStart
   Local nEnd
   Local ii

   DEFAULT nRows TO -1

   BEGIN SEQUENCE WITH __BreakBlock()
      IF s_aOraClipCursors[nCursor]["completed"]
         s_aOraClipCursors[nCursor]["data"] := {}
         aTableData := {}
      ELSE
         s_aOraClipCursors[nCursor]["data"] := {}
         IF nRows > -1
            For nPos := 1 To nRows
               OraFetchSelect(nCursor)
               IF Len(s_aOraClipCursors[nCursor]["data"]) > 0
                  AAdd(aDataRet, s_aOraClipCursors[nCursor]["data"])
               ENDIF
            Next nPos
         ELSE
            Do While OraFetchSelect(nCursor) == 0
               IF Len(s_aOraClipCursors[nCursor]["data"]) > 0
                  AAdd(aDataRet, s_aOraClipCursors[nCursor]["data"])
               ENDIF
            EndDo
         ENDIF
         aTableData := aDataRet
      ENDIF
      //
      //hData := s_aOraClipCursors[nCursor]
      //IF Len(hData["ret"]) > 0
      //   aRet := hData["ret"]
      //   nStart := hData["curpos"]
      //
      //   IF nRows == -1
      //      Do While nStart <= Len(aRet)
      //         AAdd(aDataRet, aRet[nStart])
      //         nStart ++
      //      EndDo
      //      aTableData := aDataRet
      //      s_aOraClipCursors[nCursor]["curpos"] := Len(aRet) + 1
      //
      //   ELSE
      //
      //      nEnd := hData["curpos"] + nRows
      //      ii := 0
      //      For nPos := nStart To nEnd
      //         AAdd(aDataRet, aRet[nStart])
      //         ii++
      //         IF ii == nRows
      //            Exit
      //         ENDIF
      //      Next nPos
      //      aTableData := aDataRet
      //      s_aOraClipCursors[nCursor]["curpos"] := nEnd + 1
      //   ENDIF
      //
      //ENDIF
   RECOVER USING e
      nRet := -1
   END SEQUENCE

Return nRet

FUNCTION csExecSQL(nCursor, cSQL, aVarSust)

   Local nRet
   Local hData
   Local oSql
   Local cBind
   Local i
   Local aItem
   Local nerror

   BEGIN SEQUENCE WITH __BreakBlock()
      hData := s_aOraClipCursors[nCursor]
      osql := SR_GetConnection()
      IF Upper(SubStr(cSql, 6)) == "BEGIN "
         IF PCount() == 3
            IF HB_IsArray(aVarSust)
               For i := Len(aVarSust) To 1 Step -1
                  cBind := ":" + AllTrim(Str(i) )
                  cSQL := StrTran(cSQL, cBind, sr_cdbvalue(aVarSust[i]))
               Next i
            ENDIF
         ENDIF
         oracleprePARE(osql:hdbc, cSQL)
         nRet := OracleExecDir(osql:hDbc)
         s_nlasterror := 0
         s_aOraClipCursors[nCursor]["errormsg"] := ""
         IF nRet == 0
            s_aOraClipCursors[nCursor]["error"] := 0
            s_aOraClipCursors[nCursor]["lastsql"] := cSql
            s_aOraClipCursors[ncursor]["rowaffected"] := GETAFFECTROWS(SR_GetConnection():hdbc)
         ELSE
            s_aOraClipCursors[nCursor]["error"] := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
            s_nlasterror := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
            s_aOraClipCursors[nCursor]["errormsg"] := SQLO_GETERRORDESCR(osql:hDBC)
            s_aOraClipCursors[nCursor]["lastsql"] := ""
            s_aOraClipCursors[ncursor]["rowaffected"] := 0
         ENDIF
      ELSE
         nRet := osql:Exec(cSql, , .F.)
         s_nlasterror := 0
         s_aOraClipCursors[nCursor]["errormsg"] := ""
         IF nRet == 0
            s_aOraClipCursors[nCursor]["error"] := 0
            s_aOraClipCursors[nCursor]["lastsql"] := cSql
            s_aOraClipCursors[ncursor]["rowaffected"] := GETAFFECTROWS(SR_GetConnection():hdbc)
         ELSE
            s_aOraClipCursors[nCursor]["error"] := osql:lasterror()
            s_aOraClipCursors[nCursor]["errormsg"] := SQLO_GETERRORDESCR(osql:hDBC)
            s_nlasterror := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
            s_aOraClipCursors[nCursor]["lastsql"] := cSql
            s_aOraClipCursors[ncursor]["rowaffected"] := 0
         ENDIF
      ENDIF
   RECOVER USING e
      nret := -1
   END SEQUENCE

Return nRet

FUNCTION csErrMsg(nCursor)

   Local nRet
   Local hData
   Local oSql
   Local e
   Local cRet := ""

   BEGIN SEQUENCE WITH __BreakBlock()
      hData := s_aOraClipCursors[nCursor]
      osql := SR_GetConnection()
      cRet :=  hData["errormsg"]
   RECOVER USING e
   END SEQUENCE

Return cRet

FUNCTION CSVALIDCNX(nCursor)

   Local lRet := .F.
   Local hData
   Local oSql
   Local e
   Local cRet := ""

   BEGIN SEQUENCE WITH __BreakBlock()
      hData := s_aOraClipCursors[nCursor]
      osql := SR_GetConnection()
      lRet := hData["nRet"] > 0
   RECOVER USING e
      lRet := .F.
   END SEQUENCE

Return lRet

FUNCTION CSUSER(nCursor)

   Local hData
   Local oSql
   Local e
   Local cRet := ""

   BEGIN SEQUENCE WITH __BreakBlock()
      hData := s_aOraClipCursors[nCursor]
      osql := SR_GetConnection()
      cRet := hData["user"]
   RECOVER USING e
      cRet := ""
   END SEQUENCE

Return cRet

FUNCTION CSVALIDCURSOR(nCursor)

   Local lRet
   Local hDAta
   Local e

   BEGIN SEQUENCE WITH __BreakBlock()
      hData := s_aOraClipCursors[nCursor]
      lRet := .T.
   RECOVER
      lRet := .F.
   END SEQUENCE

Return lRet

FUNCTION CSXSETRDD
Return NIL

FUNCTION OraExists(nCursor, cTable, cWhere, aVarSust)

   Local nlen := 0
   Local aRet := {}
   Local nErro
   Local cSql
   Local i
   Local cwhere1
   Local cBind

   IF PCount() < 3
      Return NIL
   ENDIF
   cSql := "select * from " +cTable

   IF PCount() == 3
      cSql +=  " where " + cwhere
   ELSEIF PCount() == 4
      For i := 1 To Len(aVarSust)
         cBind := ":" + AllTrim(Str(i))
         cwhere := StrTran(cwhere, cBind, sr_cdbvalue(aVarSust[i]))
      Next i
      cSql += " where " +  cwhere
   ENDIF
   nErro := SR_GetConnection():Exec(cSql, , .T., @aret)
   IF nErro == 0
      Return Len(aRet) > 0
   ENDIF

Return .F.

FUNCTION OraMin(nCursor, cTable, cColumn , cWhere , aVarSust)

   Local nlen := 0
   Local aRet := {}
   Local nErro
   Local cSql
   Local cwhere1
   Local cBind
   Local i

   IF PCount() < 3
      Return NIL
   ENDIF
   cSql := "select mim( " +cColumn + " ) from " +cTable

   IF PCount() == 4
      cSql +=  " where " + cwhere
   ELSEIF PCount() == 5
      For i := Len(aVarSust) To 1 Step -1
         cBind := ":" + AllTrim(Str(i))
         cwhere := StrTran(cwhere, cBind, sr_cdbvalue(aVarSust[i]))
      Next i
      cSql += " where " +  cwhere
   ENDIF

   nErro := SR_GetConnection():Exec(cSql, , .T., @aret)

   IF nErro ==0
      s_aOraClipCursors[nCursor]["error"] := 0
      s_aOraClipCursors[nCursor]["lastsql"] := cSql
      s_aOraClipCursors[ncursor]["rowaffected"] := GETAFFECTROWS(SR_GetConnection():hdbc)
      s_nlasterror := 0
      Return aRet[1, 1]
   ELSE
      s_aOraClipCursors[nCursor]["error"] := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
      s_nlasterror := SQLO_GETERRORCODE(SR_GetConnection():hDBC)
      s_aOraClipCursors[nCursor]["lastsql"] := cSql
      s_aOraClipCursors[ncursor]["rowaffected"] := 0
   ENDIF

Return NIL

#define _ORATBROWSE_EXIT             1
#define _ORATBROWSE_REFRESHALL       2
#define _ORATBROWSE_REFRESHCURRENT   3
#define _ORATBROWSE_METHOD           4
#define _ORATBROWSE_SEARCH           5
#define _ORATBROWSE_SEARCH_NEXT      6
#define _ORATBROWSE_FILTER           7
#define _ORATBROWSE_FILTER_BACK      8
#define _ORATBROWSE_FILTER_RESET     9
#define _ORATBROWSE_ORDER_BY        10
#define _ORATBROWSE_ORDER_RESET     11

FUNCTION OraTBrNew(nTop, nLeft, nBottom, nRight)
Return tbrowsedb(nTop, nLeft, nBottom, nRight)

#define COMPILE(cExp) &("{||"+cExp+"}")

FUNCTION OraColumnNew(cHeading, bBlock)
Return TBColumnNew(cHeading, COMPILE(bBlock))

FUNCTION OraTBrowse(nCursor1, cSql, c, oBrowse, bBLock)

   Local cTempFile
   Local aReg := {}
   Local i
   Local aRet := {}
   Local lRet := .T.
   Local nKey
   Local oSql := SR_GetConnection()
   Local oCol

   FClose(HB_FTEMPCREATEEX(@cTempFile, , "tmp", ".dbf"))

   osql:Exec(cSql, , .T., , cTempFile)

   Do While lRet
      obrowse:forcestable()
      aReg := {}
      For i := 1 To FCount()
         //AAdd(aReg, Eval(obrowse:GetColumn(i):Block))
         oCol := oBrowse:getcolumn(i)
         AAdd(aReg, FieldGet(i))
      Next i
      nKey := Inkey(0)
      aRet := Eval(bBLock, nkey, obrowse, aReg)
      IF Aret == NIL
         Loop
      ENDIF
      Switch aRet[1]
      Case _ORATBROWSE_METHOD
         oBrowse:applykey(nKey)
         Exit
      Case _ORATBROWSE_REFRESHALL
         ZAP
         osql:Exec(cSql, , .T., , cTempFile)
         GO TOP
         Exit
      Case _ORATBROWSE_EXIT
        Ret := .F.
      EndSwitch
   EndDo

Return 0

FUNCTION ORALASTSQL()
Return NIL

INIT FUNCTION OVERRIDESIZE

   OVERRIDE METHOD SQLLen IN CLASS SR_CONNECTION WITH MySQLLen

Static Function mySQLLen(nType, nLen, nDec)

   Local cType := "U"
   Local Self := QSelf()

   DEFAULT nDec TO -1

   Switch nType
   Case SQL_CHAR
   Case SQL_VARCHAR
   Case SQL_NVARCHAR
      IF IIf(SR_SetNwgCompat(), nLen != 4000 .AND. nLen != 2000, .T.)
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
      IF nLen > 19 .AND. nDec > 10 .AND. !(nLen = 38 .AND. nDec = 0)
         nLen := 20
         nDec := 6
      ENDIF
      IF nDec > 3 .AND. !(nLen = 38 .AND. nDec = 0)
         nLen := 14
      ENDIF
      IF !(nLen = 38 .AND. nDec = 0)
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
      nLen := 10
      Exit
   Case SQL_GUID
      nLen := 36
   EndSwitch

Return nLen

FUNCTION orarownum(nCursor)
Return s_aOraClipCursors[nCursor]["curpos"]

FUNCTION oraGoto(n, aDados, nRow)

   Local nRet := 0
   Local e

   DEFAULT aDados TO {}
   s_aOraClipCursors[n]["curpos"] := nRow
   BEGIN SEQUENCE WITH __BreakBlock()
      s_aOraClipCursors[n]["curpos"] := nRow
      aDados := s_aOraClipCursors[n]["ret"][s_aOraClipCursors[n]["curpos"]]
   RECOVER USING e
      nRet := -1
   END SEQUENCE

Return nRet

FUNCTION ORAROWCOUNT(nCursor)
Return s_aOraClipCursors[nCursor]["rowaffected"]

FUNCTION OraFName(n, nPos)

   Local aTmp

   IF Len(s_aOraClipCursors[n]["aFields"]) == 0 .OR. nPos <= 0
      s_aOraClipCursors[n]["errormsg"] := "vetor vazio ou Posicao <= 0"
      Return NIL
   ENDIF
   IF Len(s_aOraClipCursors[n]["aFields"]) >1 .AND. nPos <= Len(s_aOraClipCursors[n]["aFields"])
      aTmp := s_aOraClipCursors[n]["aFields"]
      Return AllTrim(aTmp[nPos, 1])
   ENDIF

   s_aOraClipCursors[n]["errormsg"] := "Indice do campo invalido"

Return NIL

FUNCTION SR_AdjustNum(a)

   Local b := AClone(a)
   Local i
   Local lNwgOldCompat := .F.

   For i := 1 To Len(b)

      //IF lNwgOldCompat
      IF b[i, 2] = "N"
         b[i, 3] ++
      ENDIF
      //ENDIF

      IF b[i, 2] = "N" .AND. b[i, 3] > 18
         b[i, 3] := 19
      ENDIF

      IF lNwgOldCompat
         IF b[i, 2] = "N" .AND. b[i, 4] >= (b[i, 3] - 1)
            b[i, 4] := Abs(b[i, 3] - 2)
         ENDIF
      ENDIF
      IF b[i, 2] == "N" .AND. b[i, 4] >= 5
         b[i, 3] +=4
      ENDIF

      IF b[i, 2] = "M"
         b[i, 3] := 10
      ENDIF

   Next i

Return b

Static Function ExecuteSql(csql, cursor, n)

   // BEGIN SEQUENCE WITH __BreakBlock()
   //    nError := OraclePrepare(SR_GetConnection():hdbc, cSql, .T.)
   // RECOVER USING e
   //    nError := -1
   // END SEQUENCE
   // IF nError > 0
   nError := Sqlo_Execute(SR_GetConnection():hdbc, cSql)
   //nError := SR_GetConnection():executeraw(cSql)
   cursor := GETORAHANDLE(SR_GetConnection():hdbc)
   // ENDIF

Return nError

Static Function OraFetch(n)

   Local oSql := SR_GetConnection()
   Local hDBC := oSql:hdbc
   Local nError
   Local hDBCHandle := s_aOraClipCursors[n]["cursor"]
   Local i
   Local aArray
   Local cCampo
   Local cAlias := s_aOraClipCursors[n]["aliastmp"]
   Local aDb

   SETORAHANDLE(hDBC, hDBCHandle)

   IF s_aOraClipCursors[n]["curpos"] <= (cAlias)->(RecCount()) .AND. s_aOraClipCursors[n]["curpos"] != 0
      (cAlias)->(DBGoTo(s_aOraClipCursors[n]["curpos"]))
   ELSEIF !s_aOraClipCursors[n]["completed"]

      nError := oSql:Fetch(, s_aOraClipCursors[n]["aFields"])

      s_aOraClipCursors[n]["eof"] := nError != 0
      s_aOraClipCursors[n]["data"] := {}
      IF nError == 0

         aArray := Array(Len(s_aOraClipCursors[n]["aFields"]))

         (cAlias)->(DBAppend())
         For i := 1 To Len(s_aOraClipCursors[n]["aFields"])
            (cAlias)->(FieldPut(i, oSql:FieldGet(i, s_aOraClipCursors[n]["aFields"])))
         Next i
         (cAlias)->(DBUnlock())
      ELSE
         //FOR i := 1 To Len(s_aOraClipCursors[n]["data"])
         aDb := s_aOraClipCursors[n]["aFields"]
         For i := 1 To Len(aDb)
            Switch adb[i, 2]
            Case "C"
               AAdd(s_aOraClipCursors[n]["data"], "")
               Exit
            Case "N"
               AAdd(s_aOraClipCursors[n]["data"], 0)
               Exit
            Case "D"
               AAdd(s_aOraClipCursors[n]["data"], CToD(""))
               Exit
            Case "L"
               AAdd(s_aOraClipCursors[n]["data"], .F.)
            EndSwitch
         Next i
         s_aOraClipCursors[n]["completed"] := .T.
         s_aOraClipCursors[n]["eof"] := .T.

         //oSql:FreeStatement()
         s_aOraClipCursors[n]["cursoropen"] := .F.
         SQLO_CLOSESTMT(hDBC)

         IF Select(s_aOraClipCursors[n]["aliastmp"]) > 0
            (s_aOraClipCursors[n]["aliastmp"])->(DBCloseArea())
            FErase(s_aOraClipCursors[n]["tmpfile"])
         ENDIF

      ENDIF

   ELSE
      (cAlias)->(DBGoTo(s_aOraClipCursors[n]["curpos"]))
   ENDIF
   IF Select(s_aOraClipCursors[n]["aliastmp"]) > 0
      For i := 1 To Len(s_aOraClipCursors[n]["aFields"])
         AAdd(s_aOraClipCursors[n]["data"], (cAlias)->(FieldGet(i)))
      Next i
   ENDIF

Return nError

Static Function OraFetchSelect(n)

   Local oSql := SR_GetConnection()
   Local hDBC := oSql:hdbc
   Local nError
   Local hDBCHandle := s_aOraClipCursors[n]["cursor"]
   Local i
   Local aArray
   Local cCampo
   Local aret := {}

   SETORAHANDLE(hDBC, hDBCHandle)

   nError := oSql:Fetch()

   s_aOraClipCursors[n]["eof"] := nError != 0

   IF nError == 0

      s_aOraClipCursors[n]["data"] := {}

      aArray := Array(Len(s_aOraClipCursors[n]["aFields"]))

      For i := 1 To Len(s_aOraClipCursors[n]["aFields"])
         AAdd(s_aOraClipCursors[n]["data"], oSql:FieldGet(i, s_aOraClipCursors[n]["aFields"]) )
      Next i

   ELSE

      s_aOraClipCursors[n]["completed"] := .T.
      s_aOraClipCursors[n]["cursoropen"] := .F.
      //oSql:FreeStatement()
      SQLO_CLOSESTMT(hDBC)

  ENDIF

Return nError

Static Function GerGhost(uDat)

   IF HB_IsChar(uDat)
      Return ""
   ELSEIF HB_IsNumeric(uDat)
      Return 0
   ELSEIF HB_IsLogical(uDat)
      Return .F.
   ELSEIF HB_IsDate(uDat)
      Return CToD("")
   ENDIF

Return ""

FUNCTION getOraclipCursor(ncursor)
Return s_aOraClipCursors[ncursor]

Static Function closecursor(n)

   Local osql := SR_GetConnection()
   Local hdbc := osql:hdbc

   BEGIN SEQUENCE WITH __BreakBlock()
      hDBCHandle := s_aOraClipCursors[n]["cursor"]
      IF s_aOraClipCursors[n]["cursoropen"]
         SETORAHANDLE(hDBC, hDBCHandle)
         //oSql:FreeStatement() // fecha o cursor antes da tabela
         SQLO_CLOSESTMT(hDBC)
         s_aOraClipCursors[n]["cursoropen"] := .F.
      ENDIF
      IF Select(s_aOraClipCursors[n]["aliastmp"]) > 0
         (s_aOraClipCursors[n]["aliastmp"])->(DBCloseArea())
         FErase(s_aOraClipCursors[n]["tmpfile"])
      ENDIF
   RECOVER USING e
   END SEQUENCE

Return NIL

#pragma BEGINDUMP

#include <hbapi.h>
#include <hbapiitm.h>

typedef int32_t sqlo_stmt_handle_t;

typedef struct _ORA_BIND_COLS
{
  char *col_name;
  int16_t sVal;
  double dValue;
  int32_t iType;
  ULONG ulValue;
  char sDate[7];
  int32_t iValue;
  char sValue[31];
  // OCIRowId *RowId;
} ORA_BIND_COLS;

typedef struct _OCI_SESSION
{
  int32_t dbh;                      // Connection handler
  int32_t stmt;                     // Current statement handler
  int32_t status;                   // Execution return value
  int32_t numcols;                  // Result set columns
  char server_version[128];
  // bellow for bind vars
  sqlo_stmt_handle_t stmtParam;
  ORA_BIND_COLS *pLink;
  uint32_t ubBindNum;
  sqlo_stmt_handle_t stmtParamRes;
  uint32_t uRows;
} OCI_SESSION;

typedef OCI_SESSION * POCI_SESSION;

HB_FUNC(GETORAHANDLE)
{
  OCI_SESSION *p = (OCI_SESSION *)hb_itemGetPtr(hb_param(1, HB_IT_POINTER));

  if (p) {
    hb_retni(p->stmt);
  }
}

HB_FUNC(SETORAHANDLE)
{
  OCI_SESSION *p  = (OCI_SESSION *)hb_itemGetPtr(hb_param(1, HB_IT_POINTER));

  if (p) {
    p->stmt = hb_parni(2);
  }
}

#pragma ENDDUMP
