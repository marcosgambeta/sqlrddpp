REQUEST ADS
#include "ads.ch"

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

Static s_hHashData := hb_hash()

Static s_TRACE_STRUCT := { ;
                         {"USUARIO",    "C", 10, 0},;
                         {"DATA",       "D", 08, 0},;
                         {"HORA",       "C", 08, 0},;
                         {"CONTADOR",   "C", 01, 0},;
                         {"TRANSCOUNT", "N", 10, 0},;
                         {"PROCESSED",  "L",  1, 0},;
                         {"COMANDO",    "M", 10, 0} ;
                       }

//
// xHarbour Project source code:
// DBEDIT() function
//
// Copyright 2003 Mauricio Abre <maurifull@datafull.com>
// www - http://www.xharbour.org
// www - http://www.harbour-project.org
//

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
// As a special exception, the Harbour Project gives permission for
// additional uses of the text contained in its release of Harbour.
//
// The exception is that, if you link the Harbour libraries with other
// files to produce an executable, this does not by itself cause the
// resulting executable to be covered by the GNU General Public License.
// Your use of that executable is in no way restricted on account of
// linking the Harbour library code into it.
//
// This exception does not however invalidate any other reasons why
// the executable file might be covered by the GNU General Public License.
//
// This exception applies only to the code released by the Harbour
// Project under the name Harbour.  If you copy code from other
// Harbour Project or Free Software Foundation releases into a copy of
// Harbour, as the General Public License permits, the exception does
// not apply to the code that you add in this way.  To avoid misleading
// anyone as to the status of such modified files, you must delete
// this exception notice from them.
//
// If you write modifications of your own for Harbour, it is your choice
// whether to permit this exception to apply to your modifications.
// If you do not wish that, delete this exception notice.
// $END_LICENSE$

// NOTE: This is a total rewrite with all features previous dbedit() had
//       plus a few more.
//       It works with or w/o 5.3 extensions
//       + Using 5.3 extensions gives mouse event handling :)
//       + Features previous dbedit() had are:
//         - User func can be a codeblock
//         - No coords = full screen
//         - No columns = fill with db structure
//       + New features in this version:
//         - Any column can be also a codeblock instead of a string
//         - Heading/footing separator is single line instead of double line
//           (see below in the code)
//         - Columns are movable via K_CTRL_UP / K_CTRL_DOWN
//         - A column can be an array of 2 items
//           In this case, the second is the codeblock to do coloring :)
//         - Userfunc is called with a third parameter, the actual TBRowse object
//           This is very useful, it increases A LOT the power of dbedit()
//         - UserFunc is also called once with nMode == -1 (initialization)
//           Prior to begin browsing
//         - You can pass pre/post blocks for later using in user func
//           (combinated with the GET system)
//
// DBEdit() is no more deprecated :)
// Have fun
//                      Mauricio

#include "dbedit.ch"
#include <inkey.ch>
#include "setcurs.ch"
#include "hbsetup.ch"
#include <common.ch>
#include "tbrowse.ch"

// E.F. 2006/04/22 - The #define DE_APPEND is for Append mode in dbEdit.
// I have used tbrowse "cargo" to assign true/false for that.
// (Append mode is undocumented Clipper's dbEdit feature)

#ifndef DE_APPEND
#define DE_APPEND  3
#endif

#define HB_COMPAT_C53

Static s_nAliasTmp := 0

FUNCTION OraEdit(nCursors, cTable, cWhere, aVarSust, nTop, nLeft, nBottom, ;
   nRight, axColumns, xUserFunc, acColumnSayPictures, acColumnHeaders, ;
   acHeadingSep, acColumnSep, acFootingSep, acColumnFootings, bPreBlock, ;
   bPostBlock )

   Local oTBR
   Local oTBC
   Local i
   Local nRet
   Local nKey
   Local bFunc
   Local nCursor
   Local cHdr
   Local nIndex
   Local lAppend
   Local lExcept
   Local cSql
   Local cCount
   Local n
   Local cBind
   Local nAt
   Local cFile
   Local nPosOrderBY
   Local cCols := ""
   Local nOldArea := Select()
   Local cAlias
   Local cQueryPage := ""
   Local nHigerBound
   Local nLowerBound
   Local nStep := 100
   Local aRet := {}
   Local cFiletoDelete := ""
   Local lInEof := .F.
   Local aTemp
   Local aPk
   Local cdesc := ""
   Local nRecno
   Local lDescIndex := .F.
   Local aTempCols := {}
   Local nApeStart := 1
   Local acolsadded := {}
   Local cTmp

   //s_hHashData := hb_hash()
   SET SERVER LOCAL
   SR_SetRDDTemp("ADT")
   IF Empty(axColumns) .OR. !HB_IsArray(axColumns)
      cCols := " * "
   ELSE
      For Each i In axColumns
         IF "||" $ I
            cTmp := "TMP" + StrZero(nApeStart++, 3)
            cCols += i + " as " + cTmp + ","
            AAdd(atempcols, {cTmp, hb_atokens(i, "||"), i})
         ELSE
            cCols += i + ","
         ENDIF
      Next

      //cCols := SubStr(cCols, 1, Len(cCols) - 1)

      For Each acolsadded In aTempCols
         For Each n In acolsadded[2]
            cCols += n + ","
         Next
      Next

      aPk := GETPRIMARYKEY(cTable)

      For Each cTmp In aPk
         IF At(Upper(cTmp), Upper(cCols)) == 0
            cCols += cTmp + ","
         ENDIF
      Next

      cCols := SubStr(cCols, 1, Len(cCols) - 1)
   ENDIF

   cSql := "Select  " + cCols + "  from " + cTable
   cCount := "select count(*) from " + cTable

   IF !Empty(cWhere) .AND. HB_IsArray(aVarSust)

      For i := 1 To Len(aVarSust)
         cBind := ":" + AllTrim(Str(i))
         cWhere := StrTran(cWhere, cBind, sr_cdbvalue(aVarSust[i]))
      Next i
     // nat := at
   ENDIF
   IF !Empty(cWhere)
      IF "ORDER BY" $ Upper(cwhere)
         IF " DESC" $ Upper(cwhere)
            lDescIndex := .T.
         ENDIF
         nPosOrderBY := AT("ORDER BY" , Upper(cwhere))

         IF !"WHERE " $ Upper(cWhere) .AND. nPosOrderBY > 1
            cSql += " where " + cWhere
            cCount += " where  " + cWhere
         ELSE
            cSql += "  " + cWhere
            cCount += "  " + cWhere
         ENDIF
      ELSE
         aPk := GETPRIMARYKEY(cTable)
         IF Len(aPk) > 0
            For Each aTemp In aPk
               cdesc += atemp + " ,"
            Next
            cdesc := SubStr(cdesc, 1, Len(cdesc) - 1)
         ENDIF
         IF !Empty(cDesc)
            cSql += " where " + cWhere + " ORDER BY " +cDesc
            cCount += " where  " + cWhere
         ELSE
            cSql += " where " + cWhere
            cCount += " where  " + cWhere
         ENDIF
      ENDIF
   ELSE
      cSql += " ORDER BY 1"
   ENDIF

   cSql :=  "select * from ( select a.*, rownum r from ( " + cSql + ") a where rownum <= :HigerBound  ) where r >= :LowerBound"
   SR_GetConnection():Exec(ccount, , .T., @aret)
   IF Len(aRet) > 0
      IF aret[1, 1] < 100
         nHigerBound := aret[1, 1]
         nLowerBound := 1
         nStep := aret[1, 1]
      ELSE
         nHigerBound := 100
         nLowerBound :=1
         nStep := 100
      ENDIF
   ELSE
      nHigerBound := 100
      nLowerBound :=1
      nStep := 100
   ENDIF
   FClose(HB_FTEMPCREATE(".", "tmp", , @cFile))
   nRet := DE_CONT
   lAppend := .F.
   s_hHashData[s_nAliasTmp] := hb_hash()

   IF s_nAliasTmp == 0
      cAlias := "tmpedit"
      s_nAliasTmp++
      s_hHashData[s_nAliasTmp] := hb_hash()
      s_hHashData[s_nAliasTmp]["cFile"] := StrTran(cfile, ".tmp", "")
   ELSE
      cAlias := "tmpedit" + StrZero(s_nAliasTmp, 3)
      s_nAliasTmp++
      s_hHashData[s_nAliasTmp] := hb_hash()
      s_hHashData[s_nAliasTmp]["cFile"] := StrTran(cfile, ".tmp", "")
   ENDIF
   s_hHashData[s_nAliasTmp]["eof"] := .F.
   refreshFullData(csql, cAlias, cfile, nHigerBound, nLowerBound, nStep)

   createkeyfrompk(calias, ctable, lDescIndex) //cria o indice temporatio em cima da pk
   cFiletoDelete := (calias)->(dbinfo(10))
   nLowerBound += nHigerBound

   IF !Used()
#ifdef HB_C52_STRICT
      DBGoBottom() // Clipper compliance: call dbgobotom() to forces error message.
#else
      // Call Errorsys() with error 2001 if not database in use.
      _SR_Throw(ErrorNew("DBCMD", 0, 2001, procname(), "Workarea not in use"))
#endif
   ELSEIF Eof() .AND. LastRec() > 0
      // DbEdit() moves cursor to the bottom record if Eof() is reached at init.
      DBGoBottom()
   ENDIF

   DEFAULT nTop TO 0
   DEFAULT nLeft TO 0
   DEFAULT nRight TO MaxCol()
   DEFAULT nBottom TO MaxRow()

   // NOTE: Heading/footing separator is SINGLE line instead of DOUBLE line
   //       this is because most codepages (unicode too) don't have DOUBLE line chars
   //       so the output is ugly with them
   //
   DEFAULT acHeadingSep TO Chr(196) + Chr(194) + Chr(196)
   DEFAULT acColumnSep TO " " + Chr(179) + " "
   DEFAULT acColumnFootings TO ""

   IF Empty(axColumns) .OR. !HB_IsArray(axColumns)

      axColumns := Array(FCount())

      For Each i In axColumns
         i := FieldName(SR_ENUMINDEX(i))
      Next

   ENDIF

   // 17/05/2006 - E.F. - Check parameters type before continue.
   // 1) Clipper avoid argument values if it is invalid.
   //    xHarbour call a run time error. IMHO this is better solution to
   //    avoid old errors in code and bad practices inherited from Clipper's days.
   // 2) There is no error base reserved to dbEdit function, then I have
   //    assigned the 1127 for this.

   // Note: The column's type doesn't need to verify. If any column type is
   //       invalid or empty, then the dbEdit() will ignore it.

   IF nTop != NIL .AND. !HB_IsNumeric(nTop)
      _SR_Throw(ErrorNew("BASE", 0, 1127, "Argument type error <" + ValType(nTop) + ">", Procname() + " <nTop>"))
   ENDIF
   IF nLeft != NIL .AND. !HB_IsNumeric(nLeft)
      _SR_Throw(ErrorNew("BASE", 0, 1127, "Argument type error <" + ValType(nLeft) + ">", Procname() + " <nLeft>"))
   ENDIF
   IF nBottom != NIL .AND. !HB_IsNumeric(nBottom)
      _SR_Throw(ErrorNew("BASE", 0, 1127, "Argument type error <" + ValType(nBottom) + ">", Procname() + " <nBottom>"))
   ENDIF
   IF nRight != NIL .AND. !HB_IsNumeric(nRight)
      _SR_Throw(ErrorNew("BASE", 0, 1127, "Argument type error <" + ValType(nRight) + ">", Procname() + " <nRight>"))
   ENDIF

   nTop := Max(0, nTop)
   nLeft := Max(0, nLeft)
   nBottom := Min(MaxRow(), nBottom)
   nRight := Min(MaxCol(), nRight)

   // In Clipper the <cUserFunc> paramenter only can be a
   // string or NIL, but in xHarbour can be a codeblock also.
   IF xUserFunc != NIL .AND. (!HB_IsString(xUserFunc) .AND. !HB_IsBlock(xUserFunc) .AND. !HB_IsLogical(xUserFunc))
      _SR_Throw(ErrorNew("BASE", 0, 1127, "Argument type error <" + ValType(xUserFunc) + ">", Procname() + " <xUserFunc>"))
   ELSE
      IF HB_IsString(xUserFunc) .AND. Empty(xUserFunc)
         xUserFunc := NIL
      ENDIF
      IF HB_IsLogical(xUserFunc) .AND. xUserFunc
         xUserFunc := NIL
      ENDIF
   ENDIF

   IF acColumnSayPictures != NIL .AND. (!HB_IsString(acColumnSayPictures) .AND. !HB_IsArray(acColumnSayPictures))
      _SR_Throw(ErrorNew("BASE", 0, 1127, "Argument type error <" + ValType(acColumnSayPictures) + ">", Procname() + " <acColumnSayPictures|cColumnSayPicture>"))
   ENDIF

   IF acColumnHeaders != NIL .AND. (!HB_IsString(acColumnHeaders) .AND. !HB_IsArray(acColumnHeaders))
      _SR_Throw(ErrorNew("BASE", 0, 1127, "Argument type error <" + ValType(acColumnHeaders) + ">", Procname() + " <acColumnHeaders|cColumnHeader>"))
   ENDIF

   IF acHeadingSep != NIL .AND. (!HB_IsString(acHeadingSep) .AND. !HB_IsArray(acHeadingSep))
      _SR_Throw(ErrorNew("BASE", 0, 1127, "Argument type error <" + ValType(acHeadingSep) + ">", Procname() + " <acHeadingSeparators|cHeadingSeparator>"))
   ENDIF

   IF acColumnSep != NIL .AND. (!HB_IsString(acColumnSep) .AND. !HB_IsArray(acColumnSep))
      _SR_Throw(ErrorNew("BASE", 0, 1127, "Argument type error <" + ValType(acColumnSep) + ">", Procname() + " <acColumnSeparators|cColumnSeparator>"))
   ENDIF

   IF acFootingSep != NIL .AND. (!HB_IsString(acFootingSep) .AND. !HB_IsArray(acFootingSep))
      _SR_Throw(ErrorNew("BASE", 0, 1127, "Argument type error <" + ValType(acFootingSep) + ">", Procname() + " <acFootingSeparators|cFootingSeparator>"))
   ENDIF

   IF acColumnFootings != NIL .AND. (!HB_IsString(acColumnFootings) .AND. !HB_IsArray(acColumnFootings))
      _SR_Throw(ErrorNew("BASE", 0, 1127, "Argument type error <" + ValType(acColumnFootings) + ">", Procname() + " <acColumnFootings|cColumnFooting>"))
   ENDIF

   IF bPreBlock != NIL .AND. !HB_IsBlock(bPreBlock)
      _SR_Throw(ErrorNew("BASE", 0, 1127, "Argument type error <" + ValType(bPreBlock) + ">", Procname() + " <bPreBlockBlock>"))
   ENDIF

   IF bPostBlock != NIL .AND. !HB_IsBlock(bPostBlock)
      _SR_Throw(ErrorNew("BASE", 0, 1127, "Argument type error <" + ValType(bPostBlock) + ">", Procname() + " <bPostBlockBlock>"))
   ENDIF

   IF HB_IsBlock(bPreBlock)
      i := bPreBlock
      bPreBlock := Array(Len(axColumns))
      AFill(bPreBlock, i)
   END

   IF HB_IsBlock(bPostBlock)
      i := bPostBlock
      bPostBlock := Array(Len(axColumns))
      AFill(bPostBlock, i)
   END

   // Save previous cursor shape and position.
   nCursor := SetCursor(SC_NONE)

   IIf(acFootingSep == NIL .AND. !Empty(acColumnFootings), acFootingSep := Chr(196) + Chr(193) + Chr(196), .T.)

   // 2007/JAN/30 - EF - To avoid dbedit blinking.
   DispBegin()

   // Create Tbrowse object
   oTBR := TBrowseDB(nTop, nLeft, nBottom, nRight)

   // E.F. 2006/04/22 - Set append mode off by default
   oTBR:Cargo := .F.

   // E.F. 2006/04/22 - Use a custom 'skipper' to handle append mode
   oTBR:SkipBlock := {|x|dbe_Skipper(x, oTBR, calias)}
   //oTBR:SkipBlock := {|x|Skipped(x, lappend)}

   IF HB_IsString(acHeadingSep)
      oTBR:headSep := acHeadingSep
   END

   IF HB_IsString(acFootingSep)
      oTBR:footSep := acFootingSep
   END

   IF HB_IsString(acColumnSep)
     oTBR:colSep := acColumnSep
   END

#ifdef HB_COMPAT_C53
   // EXTENSION: Move columns inside dbedit :)
   oTBR:setKey(K_CTRL_UP, {||_MoveCol(oTBR, K_CTRL_UP), 0})
   oTBR:setKey(K_CTRL_DOWN, {||_MoveCol(oTBR, K_CTRL_DOWN), 0})
#endif

   // Build columns
   //
   For Each i In axColumns

      IF !Empty(i)

         nIndex := SR_ENUMINDEX(i)
         cTmp := ""
         IF "||" $ i
            n := AScan(atempcols, {|x|x[3] == i})
            IF n > 0
               cTmp := atempcols[n, 1]
            ENDIF
         ENDIF

         IF HB_IsArray(i)
            bFunc := IIf(HB_IsBlock(i[1]), i[1], &("{||" + i[1] + "}"))
         ELSE
            IF !Empty(cTmp)
               bFunc := IIf(HB_IsBlock(cTmp), cTmp, &("{||" + cTmp + "}"))
            ELSE
               bFunc := IIf(HB_IsBlock(i), i, &("{||" + i + '}'))
            ENDIF
         ENDIF

         IF HB_IsMemo(Eval(bFunc))
            bFunc := {||"  <Memo>  "}
         ENDIF

         cHdr := i

         IF HB_IsString(acColumnHeaders)
            cHdr := acColumnHeaders
         ELSEIF HB_IsArray(acColumnHeaders) .AND. Len(acColumnHeaders) >= nIndex .AND. acColumnHeaders[nIndex] != NIL // handle empty column headers
            cHdr := acColumnHeaders[nIndex]
         ENDIF

         IF HB_IsBlock(cHdr)
            cHdr := "<block>"
         ENDIF

         oTBC := TBColumnNew(cHdr, bFunc)

         IF HB_IsArray(i)
            oTBC:colorBlock := i[2]
         ENDIF

         IF HB_IsArray(acColumnSep)
            oTBC:colSep := acColumnSep[nIndex]
         ENDIF

         IF HB_IsArray(acHeadingSep)
            oTBC:headSep := acHeadingSep[nIndex]
         ENDIF

         IF HB_IsArray(acFootingSep)
            oTBC:footSep := acFootingSep[nIndex]
         ENDIF

         IF HB_IsArray(acColumnFootings)
            oTBC:footing := acColumnFootings[nIndex]
         ELSEIF HB_IsString(acColumnFootings)
            oTBC:footing := acColumnFootings
         ENDIF

         IF HB_IsArray(acColumnSayPictures) .AND. Len(acColumnSayPictures) >= nIndex
            oTBC:picture := acColumnSayPictures[nIndex]
         ELSEIF HB_IsString(acColumnSayPictures)
            oTBC:picture := acColumnSayPictures
         ENDIF

         IF HB_IsArray(bPreBlock)

            IF HB_IsLogical(bPreBlock[nIndex])
               bPreBlock[nIndex] := IIf(bPreBlock[nIndex], {||.T.}, {||.F.})
            ENDIF

            oTBC:preBlock := bPreBlock[nIndex]

         ENDIF

         IF HB_IsArray(bPostBlock)

            IF HB_IsLogical(bPostBlock[nIndex])
               bPostBlock[nIndex] := IIf(bPostBlock[nIndex], {||.T.}, {||.F.})
            ENDIF

            oTBC:postBlock := bPostBlock[nIndex]

         ENDIF

         oTBR:addColumn(oTBC)

      ENDIF

   Next

   DispEnd()

   IF Len(axColumns) == 1
      oTBR:setKey(K_LEFT, NIL)
      oTBR:setKey(K_RIGHT, NIL)
   ENDIF

   IF Empty(xUserFunc)
      bFunc := {||IIf(HB_IsNumeric(nKey) .AND. (Chr(LastKey()) $ Chr(K_ESC) + Chr(K_ENTER)), DE_ABORT, DE_CONT)}
   ELSEIF !HB_IsLogical(xUserFunc)
      bFunc := IIf(HB_IsBlock(xUserFunc), xUserFunc, &("{|x, y, z|" + xUserFunc + "(x,y,z)}"))
      oTBR:setKey(K_ESC, NIL)
   ENDIF

#ifdef HB_EXTENSION
   // xHarbour extension: call UDF with DE_INIT mode.
   nRet := dbe_CallUDF(bFunc, DE_INIT, oTBR:colPos, , oTBR, csql, cCount, cfile, calias, @nHigerBound, @nLowerBound, nStep, cTable)
#endif

   oTBR:ForceStable()
   oTBR:DeHilite()

   IF hb_IsLogical(xUserFunc) .AND. xUserFunc = .F.
      nRet := DE_ABORT
   ENDIF

   nKey := 0
   lAppend := oTBR:Cargo
   lExcept := .F.

   /////////////////////
   // PROCESSING LOOP //
   /////////////////////

   Do While nRet != DE_ABORT

      IF nRet = DE_CONT

         oTBR:RefreshCurrent()
         //oTBR:RefreshAll()

      ELSEIF nRet = DE_REFRESH

         oTBR:RefreshAll()

         IF lAppend
            lAppend := .F.
            oTBR:Cargo := .F.
            oTBR:GoBottom()
         ENDIF

         nRet := DE_CONT

      ENDIF

      oTBR:ForceStable()
      IF (Eof() .OR. s_hHashData[s_nAliasTmp]["eof"])

         nRecno := RecNo()

         SR_GetConnection():Exec(ccount, , .T., @aret)
         IF Len(aRet) >0
            IF (calias)->(LastRec()) < aret[1, 1]
               nHigerBound += nStep
               refreshFullData(csql, cAlias, cfile, nHigerBound, nLowerBound, nStep)
               nLowerBound += nStep
               otbr:refreshall()
               DBGoTo(nrecno)
               oTbr:forcestable()
               oTbr:down():forcestable()
            ENDIF
         ENDIF
         //oTbr:up():forcestable()
      ENDIF
      s_hHashData[s_nAliasTmp]["eof"] := .F.
      IF nRet = DE_CONT

         IF !lExcept

            IF dbe_emptydb()
               nRet := dbe_CallUDF(bFunc, DE_EMPTY, oTBR:colPos, GetCurValue(calias), oTBR, csql, cCount, cfile, calias, @nHigerBound, @nLowerBound, nStep, cTable)

            ELSEIF oTBR:HitTop
               oTBR:HitTop := .F.
               nRet := dbe_CallUDF(bFunc, DE_HITTOP, oTBR:colPos, GetCurValue(calias), oTBR, csql, cCount, cfile, calias, @nHigerBound, @nLowerBound, nStep, cTable)

            ELSEIF oTBR:HitBottom
               oTBR:HitBottom := .F.
               nRet := dbe_CallUDF(bFunc, DE_HITBOTTOM, oTBR:colPos, GetCurValue(calias), oTBR, csql, cCount, cfile, calias, @nHigerBound, @nLowerBound, nStep, cTable)

            ENDIF

         ELSE

            //nRet := dbe_CallUDF(bFunc, DE_EXCEPT, oTBR:colPos, GetCurValue(calias), oTBR, , , , , , , cTable)
            lExcept := .F.
            IF LastKey() == K_ENTER
               oTBR:RefreshCurrent()
            ENDIF
         ENDIF

         // No keystrokes pending...
         IF NextKey() = 0
            dbe_CallUDF(bFunc, DE_IDLE, oTBR:colPos, GetCurValue(calias), oTBR, csql, cCount, cfile, calias, @nHigerBound, @nLowerBound, nStep, cTable)
            // force dbedit DE_CONT state after IDLE mode.
            nRet := DE_CONT
         ENDIF

      ENDIF

      IF nRet == DE_ABORT
         Exit

      ELSEIF nRet == DE_REFRESH
         Loop

      //ELSEIF nRet == DE_APPEND .AND. !oTBR:Cargo
      //
      //   oTBR:Cargo := .T.
      //   lAppend := .T.
      //
      //   IF !Eof() .OR. !dbe_emptydb()
      //      oTBR:Down()
      //   ENDIF
      //
      //   oTBR:RefreshCurrent()
      //   oTBR:ForceStable()
      //   nRet := DE_CONT

      ENDIF

      oTBR:Hilite()

      IF NextKey() != 0
         nKey := Inkey()
      ELSE
         nKey := Inkey(0)
      ENDIF

      IF nKey != 0

         nRet := dbe_CallUDF(bFunc, DE_EXCEPT, oTBR:colPos, GetCurValue(calias), oTBR, csql, cCount, cfile, calias, @nHigerBound, @nLowerBound, nStep, ctable)

         IF nRet == DE_ABORT
            Exit
         ENDIF

         IF dbe_ProcessKey(nKey, oTBR) = DE_ABORT
            Exit
         ENDIF

         IF HB_IsBlock(SetKey(nKey))
            Eval(SetKey(nKey), ProcName(1), ProcLine(1), "")
         ENDIF

         lExcept := !dbe_cursorkey(nKey)

      ENDIF

   EndDo

   SetCursor(nCursor)
   SetPos(row(), 0)
   IF Select(cAlias ) > 0
      (cAlias)->(DBCloseArea())
   ENDIF
   IF nOldArea > 0
      Select(nOldArea)
   ENDIF
   IF File(s_hHashData[s_nAliasTmp]["cFile"] + "sqllog.dbf")
      FErase(s_hHashData[s_nAliasTmp]["cFile"] + "sqllog.dbf")
      FErase(s_hHashData[s_nAliasTmp]["cFile"] + "sqllog.dbt")
   ENDIF
   IF s_nAliasTmp > 0
      s_nAliasTmp--
   ENDIF
   FErase(cFiletoDelete)
   IF File(StrTran(cFiletoDelete, ".tmp", ".adi"))
      FErase(StrTran(cFiletoDelete, ".tmp", ".adi"))
   ENDIF

// Clipper's NG says that DBEdit always returns NIL, but doesn't.
Return 0 //.T.

//-----------------------------------------------------//
Static Function dbe_CallUDF(bFunc, nMode, nColPos, avalue, oTBR, csql, cCount, cfile, calias, nHigerBound, nLowerBound, nStep, cTable)
//-----------------------------------------------------//

   Local nRet
   Local nRec
   Local nKey
   Local nLastRec
   Local lDeleted
   Local lChanged
   Local aret := {}
   Local aField
   Local aVal
   Local cValues
   Local aValues := {}

   nRet := DE_CONT

   IF nMode == DE_INIT

      nKey := NextKey()

      IF nKey == K_ENTER .OR. nKey == K_ESC
         Inkey()
         Return DE_ABORT
      ENDIF

      Do While nKey != 0
         Inkey()
         dbe_ProcessKey(nKey, oTBR)
         nRet := dbe_return(Eval(bFunc, DE_EXCEPT, nColPos, GetCurValue(calias)))
         IF nRet == DE_ABORT
            Exit
         ELSEIF nRet == DE_REFRESH
            //refreshFullData(csql, calias)
            oTBR:RefreshAll()
            oTBR:ForceStable()
         ELSEIF nRet == DE_CONT
            oTBR:RefreshCurrent()
            oTBR:ForceStable()
         ENDIF
         nKey := NextKey()
      EndDo

      IF nRet != DE_ABORT
         nRet := dbe_return(Eval(bFunc, DE_INIT, nColPos, GetCurValue(calias), oTBR))
      ENDIF

      Return nRet

   ELSEIF nMode == DE_EXCEPT

      oTBR:DeHilite()
      oTBR:ColorRect({oTBR:rowpos, oTBR:colpos, oTBR:rowpos, oTBR:colpos}, {1, 2})

   ELSEIF nMode == DE_IDLE .OR. nMode == DE_EMPTY

      KEYBOARD Chr(0)
      Inkey()

   ENDIF

   lDeleted := Deleted()
   nRec := RecNo()
   nLastRec := (cAlias)->(LastRec())

   // Call UDF
   aValues := GetCurValue(calias)
   nkey := LastKey()
   IF nKey == K_ENTER .OR. nKey == K_DEL
      GETREFRESHCURVALUE(cAlias, ctable)
      aValues := GetCurValue(calias)
   ENDIF
   SR_StartLog()
   nRet := dbe_return(Eval(bFunc, nMode, nColPos,  aValues, oTBR))
   SR_StopLog()

   IF nRet == DE_REFRESH

      IF nKey == K_DEL
         if IsPrimaryKeyDeleted(cAlias, cTable)
            (calias)->(RLock())
            (calias)->(DBDelete())
            (calias)->(DBUnlock())
         ENDIF
         SR_GetConnection():Exec(cCount, , .T., @aret)
      ELSEIF nKey == K_INS

         //nHigerBound++
         //refreshFullData(csql, cAlias, cfile, nHigerBound, nLowerBound, nStep)
         //nLowerBound += 1
         //nLastRec := (cAlias)->(LastRec())
         insertupdated(cAlias, cTable)
         otbr:refreshall()
         //cSql := SR_GetConnection():cLastcomm
         //IF Upper(ctable) $ Upper(cSql) .AND. "INSERT" $ Upper(cSql )
         //   cValues := SubStr(cSql, At("VALUES", Upper(cSql)))
         //   cSql := StrTran(csql, cvalues, "")
         //   cvalues := AllTrim(values)
         //   cSql := AllTrim(cSql)
         //   cSql := SubStr(csql, At("(", csql) + 1)
         //   csql := StrTran(csql, ")", "")
         //   cvalues := AllTrim(cvalues)
         //   cvalues := SubStr(cvalues, At("(", cvalues) + 1)
         //   cvalues := StrTran(cvalues, ")", "")
         //   aField := hb_atokens(csql, ",")
         //   aVal := hb_atokens(cvalues, ",")
         //   (calias)->(DBAppend())
         //   For i := 1 To Len(afield)
         //      BEGIN SEQUENCE WITH __BreakBlock()
         //         (calias)->(FieldPut((calias)->(FieldPos(aField[i])), aval[i]))
         //      RECOVER
         //      END SEQUENCE
         //   Next i
         //ENDIF
         //
         SR_GetConnection():Exec(cCount, , .T., @aret)
         //
      ELSE
         IF nKey == K_ENTER
            GETREFRESHCURVALUE(cAlias, cTable)
            //aValues := GetCurValue(calias)
         ENDIF
         SR_GetConnection():Exec(cCount, , .T., @aret)
      ENDIF

   ENDIF
   // A change was occurred on UDF (append, delete or skip).
   lChanged := (nLastRec != (cAlias)->(LastRec()) .OR. Deleted() != lDeleted .OR. nRec != RecNo())

   IF Len(aret ) > 0 .AND. nRet == DE_REFRESH
      lChanged := lChanged .OR. RecCount() != aret[1, 1]
   ENDIF
   IF nRet == DE_ABORT .OR. nRet = DE_APPEND
      Return nRet
   ENDIF

   // The UDF has changed db/record, so dbedit need to be refreshed.
   IF nRet == DE_REFRESH
      //refreshFullData(csql, calias, cfile)
      otbr:refreshall()
   ENDIF
   IF lChanged

      IF (cAlias)->(LastRec()) > nLastRec // append.

         nKey := NextKey()
         //refreshFullData(csql, calias)

         IF (nKey != 0 .AND. !dbe_CursorKey(nKey)) .OR. (calias)->(ordkeyno()) < oTBR:RowPos
            oTBR:Gotop()
         ENDIF
         //IF (Set(_SET_DELETED) .AND. Deleted()) .OR. (!Empty(dbfilter()) .AND. !&(dbFilter()))
         //   DBSkip()
         //ENDIF
         //IF Eof()
         //   DBGoBottom()
         //ENDIF
         //
         //otbr:forceStable()
         //

      ELSEIF (calias)->(LastRec()) < nLastRec .OR. aret[1, 1] < (calias)->(RecCount()) // pack

         oTBR:RowPos := 1

      ELSEIF (calias)->(Deleted()) .AND. (cAlias)->(LastRec()) != 0 .OR. aret[1, 1] <= (calias)->(RecCount()) // deleted

         IF SET(_SET_DELETED)
            Do While !Eof() .AND. Deleted()
               DBSkip()
            EndDo
         ELSE
            dbe_syncpos(oTBR)
         ENDIF

      ELSEIF nRec != RecNo() // moved.

         dbe_syncpos(oTBR)

      ENDIF

      IF (Eof() .AND. (cAlias)->(LastRec()) > 0)

         DBSkip(-1)

         oTBR:Up():forceStable()
         //s_hHashData[calias]["eof"] := .F.
         // // DBGoBottom()
         //culik comentado para teste
         //nHigerBound += nStep
         //refreshFullData(csql, cAlias, cfile, nHigerBound, nLowerBound, nStep)
         //nLowerBound += nStep
      ENDIF

      nRet := DE_REFRESH

   ENDIF
   IF Eof()
      //DBSkip(-1)

      //oTBR:Up():forceStable()
      //culik comentado para teste
      //nHigerBound += nStep
      //refreshFullData(csql, cAlias, cfile, nHigerBound, nLowerBound, nStep)
      //nLowerBound += nStep
   ELSEIF Bof()
      //IF nHigerBound > nStep
      //   nHigerBound -= nStep
      //   nLowerBound -= nStep
      //   refreshFullData(csql, cAlias, cfile, nHigerBound, nLowerBound, nStep)
      //   nLowerBound += nStep
      //ELSE
      //   nLowerBound :=100
      //   nLowerBound := 1
      //   refreshFullData(csql, cAlias, cfile, nHigerBound, nLowerBound, nStep)
      //   nLowerBound += nStep
      //ENDIF
      //
   ENDIF

Return nRet

// dbe_Skipper()
//
// Handle record movement requests from Tbrowse object.
//
// This is a special "skipper" that handles append mode. It
// takes two parameters instead of the usual one. The second
// parameter is a reference to the Tbrowse object itself. The
// Tbrowse's "cargo" variable contains information on whether
// append mode is turned on. This function was based from:
// clipper\source\samples\tbdemo.prg

//---------------------------------------//
Static Function dbe_Skipper(nSkip, oTb, calias)
//---------------------------------------//

   Local lAppend := oTb:Cargo
   Local i := 0

   lEof := .F.
   Do Case
   Case (nSkip = 0 .OR. LastRec() = 0)
      // Skip 0 (significant on a network)
      DBSkip(0)
   Case (nSkip > 0 .AND. !Eof())
      Do While (i < nSkip) // Skip Foward
         DBSkip(1)
         i++
         IF Eof() .AND. !lAppend
            s_hHashData[s_nAliastmp]["eof"] := .T.
            DBSkip(-1)
            i--
            Exit
         ENDIF
      EndDo
   Case (nSkip < 0)
      Do While (i > nSkip) // Skip backward
         DBSkip(-1)
         IF Bof()
            Exit
         ENDIF
         i--
      EndDo
   EndCase

Return i

#ifdef HB_COMPAT_C53
Static Function _MoveCol(oTBR, nKey)

   Local oTBR1
   Local oTBR2

   IF nKey == K_CTRL_DOWN .AND. oTBR:colPos < oTBR:colCount
      oTBR1 := oTBR:getColumn(oTBR:colPos)
      oTBR2 := oTBR:getColumn(oTBR:colPos + 1)
      oTBR:setColumn(oTBR:colPos, oTBR2)
      oTBR:SetColumn(oTBR:colPos + 1, oTBR1)
      oTBR:colPos++
      oTBR:invalidate()
   ELSEIF nKey == K_CTRL_UP .AND. oTBR:colPos > 1
      oTBR1 := oTBR:getColumn(oTBR:colPos)
      oTBR2 := oTBR:getColumn(oTBR:colPos - 1)
      oTBR:setColumn(oTBR:colPos, oTBR2)
      oTBR:SetColumn(oTBR:colPos - 1, oTBR1)
      oTBR:colPos--
      oTBR:invalidate()
   ENDIF

Return NIL
#endif

//-----------------------------------//
Static Function dbe_emptydb()
//-----------------------------------//
// Verify if the current dbf is empty.
//------------------------------------*

   Local lEmpty

   IF LastRec() == 0
      Return .T.
   ENDIF

   IF !Empty(dbFilter())
      lEmpty := (Eof() .OR. RecNo() > LastRec())
   ELSEIF IndexOrd() == 0
      lEmpty := ((Eof() .OR. RecNo() > LastRec()) .AND. Bof())
   ELSE
      //lEmpty := (OrdKeyCount() == 0) // this code decrease dbedit's speed at large table.
      lEmpty := (OrdKeyNo() == 0)
   ENDIF

Return lEmpty

//----------------------------------------//
Static Function dbe_processKey(nKey, oTb)
//----------------------------------------//

   Local nRet := DE_CONT

#ifdef HB_COMPAT_C53
   IF oTb:ApplyKey(nKey) == TBR_EXIT
      nRet := DE_ABORT
   ENDIF
#else
   // xHarbour without 5.3 extensions code
   Switch nKey
   Case K_DOWN       ; oTb:down()     ; Exit
   Case K_UP         ; oTb:up()       ; Exit
   Case K_LEFT       ; oTb:left()     ; Exit
   Case K_RIGHT      ; oTb:right()    ; Exit
   Case K_PGDN       ; oTb:pageDown() ; Exit
   Case K_PGUP       ; oTb:pageUp()   ; Exit
   Case K_CTRL_PGUP  ; oTb:goTop()    ; Exit
   Case K_CTRL_PGDN  ; oTb:goBottom() ; Exit
   Case K_HOME       ; oTb:home()     ; Exit
   Case K_END        ; oTb:end()      ; Exit
   Case K_CTRL_HOME  ; oTb:panHome()  ; Exit
   Case K_CTRL_END   ; oTb:panEnd()   ; Exit
   Case K_CTRL_LEFT  ; oTb:panLeft()  ; Exit
   Case K_CTRL_RIGHT ; oTb:panRight()
   EndSwitch
#endif

Return nRet

//--------------------------------//
Static Function dbe_Return(n)
//--------------------------------//

   IF !hb_isnumeric(n)
      n := DE_CONT
   ELSEIF n < DE_ABORT .OR. n > DE_APPEND
      n := DE_CONT
   ENDIF

Return n

//----------------------------------//
Static Function dbe_cursorkey(nKey)
//----------------------------------//

   Local aKeys := {K_LEFT, ;
                   K_RIGHT, ;
                   K_CTRL_LEFT, ;
                   K_CTRL_RIGHT, ;
                   K_UP, ;
                   K_DOWN, ;
                   K_HOME, ;
                   K_END, ;
                   K_CTRL_HOME, ;
                   K_CTRL_END, ;
                   K_PGUP, ;
                   K_PGDN, ;
                   K_CTRL_PGUP, ;
                   K_CTRL_PGDN}

Return (AScan(aKeys, nKey) != 0)

//------------------------------//
Static Function dbe_syncpos(oTb)
//------------------------------//

   Local nRec := RecNo()
   Local nKeyNo := 0
   Local nDel := 0
   Local lDeleted := .F.

   IF IndexOrd() != 0

      nKeyNo := OrdKeyNo()
      DBSkip(-1)

      IF Bof()
         oTb:RowPos := 1
      ELSE
         lDeleted := Set(_SET_DELETED, .F.)
         IF !lDeleted
            DBGoTo(nRec)
            oTb:RowPos := nKeyNo
         ELSE
            DBGoTop()
            Do While !Eof() .AND. RecNo() != nRec
               IF Deleted()
                  nDel++
               ENDIF
               DBSkip()
            EndDo
            DBGoTo(nRec)
            oTb:RowPos := nKeyNo - nDel
         ENDIF
         Set(_SET_DELETED, lDeleted)
      ENDIF

   ELSE

      IF nRec < oTb:RowCount
         oTb:RowPos := nRec
      ENDIF

   ENDIF

Return NIL

FUNCTION GetCurValue(calias)

   Local n
   Local aTemp := {}

   For n := 1 To (cAlias)->(FCount())
      AAdd(aTemp,(cAlias)->(FieldGet(n)))
   Next n
   AAdd(aTemp,(calias)->(RecNo()))

Return aTemp

Static Function refreshFullData(csql, cAlias, cfile, nHigh, nLow, nStep)

   Local nRecno := 0
   Local ckey
   Local nBeforeTotRec := 0
   Local nAfterRec := 0

   DEFAULT cFile TO (calias)->(dbinfo(10))

   //IF Select(caLias) > 0
   //   ZAP
   //ENDIF
   //cSql := StrTran(csql, ":HigerBound", Str(nHigh))
   //cSql := StrTran(csql, ":LowerBound", Str(nLow))
   //
   //SR_GetConnection():Exec(cSql, , .T., , cfile, cAlias)
   //(calias)->(DBGoTop())
   nBeforeTotRec := (calias)->(RecCount())
   IF Select(caLias) > 0
      IF (calias)->(Eof())
         nRecno := nBeforeTotRec
      ELSE
         nRecno := (calias)->(RecNo())
      ENDIF
   ENDIF
   cSql := StrTran(csql, ":HigerBound", Str(nHigh))
   cSql := StrTran(csql, ":LowerBound", Str(nLow))

   SR_GetConnection():Exec(cSql, , .T., , cfile, cAlias)
   nAfterRec := (calias)->(RecCount())

   IF nAfterRec > nrecno .AND. nBeforeTotRec<nAfterRec
      IF nrecno == 0
         (calias)->(DBGoTop())
      ELSE
         (calias)->(DBGoTo(nrecno + 1))
      ENDIF
   ENDIF

Return NIL

FUNCTION GETPRIMARYKEY(cTable)

   Local aRet := {}
   Local aFields := {}
   Local aTemp
   Local cSql

   IF "." $ CTABLE
      CSQL :=  "SELECT cols.table_name, cols.column_name, cols.position, cons.status, cons.owner FROM all_constraints cons, all_cons_columns cols WHERE cols.table_name = " + sr_cdbvalue(Upper(AllTrim(SubStr(cTable, AT('.', CTABLE) + 1))) ) + " AND cons.constraint_type = 'P' AND cons.constraint_name = cols.constraint_name AND cons.owner = cols.owner ORDER BY cols.table_name, cols.position"
   ELSE
      CSQL :=  "SELECT cols.table_name, cols.column_name, cols.position, cons.status, cons.owner FROM all_constraints cons, all_cons_columns cols WHERE cols.table_name = " + sr_cdbvalue(Upper(AllTrim(cTable)) ) + " AND cons.constraint_type = 'P' AND cons.constraint_name = cols.constraint_name AND cons.owner = cols.owner ORDER BY cols.table_name, cols.position"
   ENDIF
   SR_GetConnection():Exec(cSql, , .T., @aret)
   IF Len(aRet) > 0
      For Each aTemp In aRet
         AAdd(aFields, AllTrim(aTemp[2]))
      Next
   ENDIF

Return aFields

FUNCTION GETREFRESHCURVALUE(calias, ctable)

   //Local cTable := (calias)->(dbinfo(10))
   Local aFields := GETPRIMARYKEY(cTable)
   Local aFields2
   Local aTemp
   Local i := 1
   Local cSql := ""
   Local aret := {}
   Local adb := (calias)->(DBStruct())
   Local nPos
   Local ckey
   Local aTmp

   IF Len(aFields) > 0
      cSql := "select * from " + ctable
      cSql += " where "

      For Each aTemp In aFields
         cKey := (calias)->(FieldGet((cAlias)->(FieldPos(aTemp))))
         IF Empty(ckey)
            cSql += " " + aTemp  + " is null "
         ELSE
            cSql += " " + aTemp  + " = " + sr_cdbvalue(ckey)
         ENDIF
         cSql += " AND "
      Next
      cSql := SubStr(cSql, 1, Len(csql) - 4)

      SR_GetConnection():Exec(cSql, , .T., @aret)
      aFields2 := SR_GetConnection():aFields
      IF Len(aret) > 0
         (calias)->(RLock())
         aTemp := aret[1]
         For Each aTmp In aFields2
            nPos := AScan(adb,{|x|x[1] == aFields2[i, 1]})
            IF nPos > 0
               (cAlias)->(FieldPut((cAlias)->(FieldPos(adb[nPos, 1])), aTemp[i]))
            ENDIF
            i++
         Next
         (calias)->(DBUnlock())
         nrecno := (calias)->(RecNo())
         (calias)->(DBGoTo(nrecno))
      ENDIF
   ENDIF

Return NIL

FUNCTION GETREFRESHCURINSVALUE(calias, ctable, calias2)

   //Local cTable := (calias)->(dbinfo(10))
   Local aFields := GETPRIMARYKEY(cTable)
   Local aFields2
   Local aTemp
   Local i := 1
   Local cSql := ""
   Local aret := {}
   Local nrec
   Local uDat
   Local cfile := (calias2)->(dbinfo(10))
   Local cfield
   Local aTmpField
   Local nposf
   Local aTmp

   IF Len(aFields) > 0
      cSql := "select * from " + ctable
      cSql += " where "

      For Each aTemp In aFields
         cSql += " " + aTemp  + " = " + sr_cdbvalue((calias)->(FieldGet((cAlias)->(FieldPos(aTemp)))))
         cSql += " AND "
      Next

      cSql := SubStr(cSql, 1, Len(csql) - 4)
      //corrigido neste ponto
      //SR_GetConnection():Exec(cSql, , .T., , cfile, cAlias2, 1)
      //(calias2)->(DBGoBottom())
      //endif

      SR_GetConnection():Exec(cSql, , .T., @aret)
      aFields2 := SR_GetConnection():aFields

      IF Len(aret) > 0
   
         //For Each aTemp In aRet
         (calias2)->(DBAppend())
         //tracelog(valtoprg(atemp), aFields2[i, 1])
         i := 1
         aTemp := aret[1]
         For Each aTmpField In aFields2
            cField := aTmpField[1]
            nposf := (cAlias2)->(FieldPos(cField))
            (cAlias2)->(FieldPut(nposf, aTemp[i]))
            ++i
         Next
         (calias2)->(dbcommit())
         (calias2)->(DBUnlock())
         //Next
   
         //nrec := (cAlias2)->(RecNo())
         //(calias2)->(DBGoTo(nrec))
   
      ENDIF

   ENDIF

Return NIL

FUNCTION IsPrimaryKeyDeleted(calias, cTable)

   Local aret := {}
   Local aFields := GETPRIMARYKEY(cTable)
   Local aFields2
   Local aTemp
   Local i := 1
   Local cSql := ""
   Local nFieldPos
   Local xVal

   IF Len(aFields) > 0
      cSql := "select * from " + ctable
      cSql += " where "
      For Each aTemp In aFields
         nFieldPos := (cAlias)->(FieldPos(aTemp))
         xval := (calias)->(FieldGet(nfieldPos))
         IF Empty(xval)
            cSql += " " + aTemp + " is null "
         ELSE
            cSql += " " + aTemp + " = " + sr_cdbvalue(xVal)
         ENDIF
         cSql += " AND "
      Next
      cSql := SubStr(cSql, 1, Len(csql) - 4)

      SR_GetConnection():Exec(cSql, , .T., @aret)
      IF Len(aRet ) == 0
         Return .T.
      ENDIF
   ENDIF

Return .F.

FUNCTION insertupdated(calias, ctable)

   Local aFields := GETPRIMARYKEY(cTable)
   Local cFields := ""
   Local cDesc := ""
   Local ctemp := (calias)->(dbinfo(10))
   Local cFileDrive := SubStr(cTemp, 1, RAt("\", cTemp) - 2)
   Local cFile := SubStr(cTemp, RAt("\", cTemp) + 1)
   Local aVal
   Local cSqlTmp := ""
   Local aTemp
   Local atemp2 := {}
   Local adb := (calias)->(DBStruct())
   Local nPos
   Local i := 1
   Local nrec
   Local cInsert := ""
   Local csql := ""
   Local cvalues := ""
   Local aField

   cFile := SubStr(cfile, 1, At(".", cfile) - 1)
   IF Len(aFields) > 0
      For Each aTemp In afields
         cFields += aTemp + ","
         cdesc += atemp + " DESC,"
         nPos := AScan(adb,{|x|Upper(x[1]) == aTemp})
         IF nPos >0
            AAdd(aTemp2, adb[npos, 2])
         ENDIF
      Next
      cdesc := SubStr(cdesc, 1, Len(cdesc) - 1)
      cFields := SubStr(cFields, 1, Len(cFields) - 1)
      cSql :=GetLastInsertCommand(cTable)

      IF !Empty(cSql)
         cValues := SubStr(cSql, At("VALUES", Upper(cSql)))
         cSql := StrTran(csql, cvalues, "")
         cvalues := AllTrim(cvalues)
         cSql := AllTrim(cSql)
         cSql := SubStr(csql, At("(", csql) + 1)
         csql := StrTran(csql, ")", "")

         cSql := AllTrim(cSql)
         cvalues := AllTrim(cvalues)
         cvalues := SubStr(cvalues, At("(", cvalues) + 1)
         cvalues := StrTran(cvalues, ")", "")
         //cvalues := StrTran(cvalues, "'", "")
         aField := hb_atokens(csql, ",")
         aVal := hb_atokens(cvalues, ",")
         //(calias)->(DBAppend())
         //FOR i := 1 To Len(afield)
         //   BEGIN SEQUENCE WITH __BreakBlock()
         //      (calias)->(FieldPut((calias)->(FieldPos(aField[i])), aval[i]))
         //   RECOVER
         //   END SEQUENCE
         //NEXT i

         cSql := "select " + cfields + " from " + cTable  + " where "
         For Each aTemp In aFields
            nPos := AScan(afield,{|x|Upper(x) == Upper(aTemp)})
            IF nPos > 0
               IF "TO_DATE(" $ Upper(aval[npos])
                  aval[nPos] := SubStr(aval[npos], At("TO_DATE(", Upper(aval[nPos])) + 8)
                  aval[npos] := StrTran(aval[npos], "'", "")
                  aval[npos] := SToD(aval[npos])
               ENDIF
               IF HB_IsChar(aval[npos])
                  cSql += " " + aTemp  + " = " +  aVal[nPos]
               ELSEIF HB_IsNumeric(aval[npos]) .OR. HB_IsDate(aval[npos])
                  cSql += " " + aTemp  + " = " +  sr_cdbvalue(aVal[nPos])
               ENDIF
               cSql += " AND "
            ENDIF
         Next
         cSql := SubStr(cSql, 1, Len(csql) - 4)
      ELSE
         csql := "select " + cfields + " from " + ctable + " where rownum <4  order by " + cDesc
      ENDIF
      USE (csql) NEW alias "INSSQLTMP" VIA "SQLRDD"
      if INSSQLTMP->(RecCount()) > 0

         inssqltmp->(DBGoTop())
         Do While !inssqltmp->(Eof())
            cSqlTmp := ""
            i := 1
            For Each aTemp In aFields
               nPos := AScan(adb,{|x|Upper(x[1]) == aTemp})
               IF nPos > 0
                  IF inssqltmp->(fieldtype(i)) == "C"
                     cSqlTmp += inssqltmp->(FieldGet(i))
                  ELSEIF inssqltmp->(fieldtype(i)) == "N"
                     IF adb[npos, 4] > 0
                        cSqlTmp += Str(inssqltmp->(FieldGet(i)), adb[npos, 3], adb[npos, 4])
                     ELSE
                        cSqlTmp += Str(inssqltmp->(FieldGet(i)), adb[npos, 3])
                     ENDIF
                  ELSEIF inssqltmp->(fieldtype(i)) == "D"
                     cSqlTmp += DToS(inssqltmp->(FieldGet(i)))
                  ENDIF
               ENDIF
               i++
            Next

            //USE (cSqlTmp) NEW Alias "INSSQLTMP2" VIA "ADSADT"

            IF !(calias)->(dbseek(csqltmp))
               GETREFRESHCURINSVALUE("INSSQLTMP", ctable, calias)
            ENDIF

            //endif
            INSSQLTMP->(DBSkip())
         EndDo
      ENDIF
      INSSQLTMP->(DBCloseArea())
   ENDIF

   //(calias)->(DBGoTo((calias)->(LastRec())))
   Select(calias)

Return NIL

//(calias)->(DBAppend())
//FOR i := 1 To Len(afield)
//   BEGIN SEQUENCE WITH __BreakBlock()
//      (calias)->(FieldPut((calias)->(FieldPos(aField[i])), aval[i]))
//   RECOVER
//   END SEQUENCE
//NEXT i

FUNCTION createkeyfrompk(calias, ctable, lDescIndex)

   Local aFields := GETPRIMARYKEY(cTable)
   Local aTemp
   Local ckey := ""
   Local i := 1
   Local aDb := (calias)->(DBStruct())
   Local lnumtostr := .F.
   Local lDatetoStr := .F.
   Local nPos
   Local aTemp2 := {}

   DEFAULT lDescIndex TO .F.

   IF Len(aFields) > 0
      IF Len(afields) == 1
         cKey := afields[1]
      ELSE
         For Each aTemp In afields
            nPos := AScan(adb,{|x|Upper(x[1]) == aTemp})
            IF nPos > 0
               AAdd(aTemp2, adb[npos, 2])
            ENDIF
         Next

         For Each aTemp In afields
            nPos := AScan(adb,{|x|Upper(x[1]) == aTemp})
            IF nPos >0
               IF adb[npos, 2] == "C"
                  ckey += atemp + "+"
               ELSEIF adb[npos, 2] == "N"
                  IF adb[npos, 4] > 0
                     ckey += "str(" + atemp + "," + Str(adb[npos, 3]) + "," + Str(adb[npos, 4]) + ")+"
                  ELSE
                     ckey += "str(" + atemp + "," + Str(adb[npos, 3]) + ")+"
                  ENDIF
               ELSEIF adb[npos, 2] == "D"
                  ckey += "dtos(" + atemp + ")+"
               ENDIF
            ENDIF
         Next
         ckey := AllTrim(ckey)
         IF SubStr(ckey, -1, 1) == "+"
            cKey := SubStr(cKey, 1, Len(ckey) - 1)
         ENDIF
      ENDIF
      IF lDescIndex
         INDEX ON &(ckey) TAG T0001 DESC
      ELSE
         INDEX ON &(ckey) TAG T0001
      ENDIF
      SET ORDER TO 1
      GO TOP
   ENDIF

Return NIL

Static Function Skipped(nRecs, lAppend)

   Local nSkipped := 0

   IF LastRec() != 0
      IF nRecs == 0
         IF Eof() .AND. !lAppend
            DBSkip(-1)
            nSkipped := -1
         ELSE
            DBSkip(0)
         ENDIF
      ELSEIF nRecs > 0 .AND. RecNo() != LastRec() + 1
         Do While nSkipped < nRecs
            DBSkip()
            IF Eof()
               IF lAppend
                  nSkipped++
               ELSE
                  DBSkip(-1)
               ENDIF
               Exit
            ENDIF
            nSkipped++
         EndDo
      ELSEIF nRecs < 0
         Do While nSkipped > nRecs
            DBSkip(-1)
            IF Bof()
               Exit
            ENDIF
            nSkipped--
         EndDo
      ENDIF
   ENDIF

   Return nSkipped

FUNCTION SR_WriteDbLog(cComm, oCnn)

   Local nAlAtual := Select()
   Local cPre := s_hHashData[s_nAliasTmp]["cFile"]

   HB_SYMBOL_UNUSED(oCnn)

   DEFAULT cComm to ""

   BEGIN SEQUENCE WITH __BreakBlock()

      IF !sr_phFile(cpre + "sqllog.dbf")
         DBCreate(cpre + "sqllog.dbf", s_TRACE_STRUCT, "DBFNTX")
      ENDIF

      Do While .T.
         DBUseArea(.T., "DBFNTX", cpre + "sqllog.dbf", "SQLLOG", .T., .F.)
         IF !NetErr()
            Exit
         ENDIF
         hb_idleSleep(500 / 1000)
      EndDo
      IF "INSERT" $ Upper(cComm)
         SQLLOG->(DBAppend())
         REPLACE SQLLOG->DATA      WITH Date()
         REPLACE SQLLOG->HORA      WITH Time()
         REPLACE SQLLOG->COMANDO   WITH cComm
         REPLACE SQLLOg->PROCESSED WITH .F.
      ENDIF
      SQLLOG->(DBCloseArea())

   RECOVER

   END SEQUENCE

   DBSelectArea(nAlAtual)

Return NIL

FUNCTION GetLastInsertCommand(cTable)

   Local CrET := ""
   Local nAlAtual := Select()
   Local cPre := s_hHashData[s_nAliasTmp]["cFile"]

   IF !sr_phFile(cpre + "sqllog.dbf")
      DBCreate(cpre + "sqllog.dbf", s_TRACE_STRUCT, "DBFNTX")
   ENDIF
   Do While .T.
      DBUseArea(.T., "DBFNTX", cpre + "sqllog.dbf", "SQLLOG", .T., .F.)
      IF !NetErr()
         Exit
      ENDIF
      hb_idleSleep(500 / 1000)
   EndDo

   SQLLOG->(DBGoBottom())
   Do While !SQLLOG->(Bof())
      IF !SQLLOG->PROCESSED .AND. Upper(CTABLE) $ Upper(SQLLOG->COMANDO)
         CRET := SQLLOG->COMANDO
         SQLLOG->(RLock())
         REPLACE SQLLOg->PROCESSED WITH .T.
         SQLLOG->(DBUnlock())
         Exit
      ENDIF
      SQLLOG->(DBSkip(-1))
   EndDo
   SQLLOG->(DBCloseArea())
   DBSelectArea(nAlAtual)

Return CRET
