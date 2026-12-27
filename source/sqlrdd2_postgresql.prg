// SQLRDD Support Classes
// WorkArea abstract class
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
#xtranslate HB_HASH([<x,...>]) => HASH(<x>)
#xtranslate HB_HALLOCATE([<x,...>]) => HALLOCATE(<x>)
#xtranslate HB_HPOS([<x,...>]) => HGETPOS(<x>)
//#xtranslate HB_HVALUEAT([<x,...>]) => HGETVALUEAT(<x>)
//#xtranslate HB_HVALUEAT([<x,...>]) => HSETVALUEAT(<x>)
#xtranslate HB_HDELAT([<x,...>]) => HDELAT(<x>)
#xtranslate HB_HEVAL([<x,...>]) => HEVAL(<x>)
#xtranslate HB_TTOS([<x>]) => TTOS(<x>)
#xtranslate HB_TTOC([<x,...>]) => TTOC(<x>)
#xtranslate HB_STRTOHEX([<c,...>]) => STRTOHEX(<c>)
#xtranslate HB_STOT([<x>]) => STOT(<x>)
#xtranslate HB_ADEL([<x,...>]) => ADEL(<x>)
#endif

#include <common.ch>
#include <hbclass.ch>
#include <error.ch>
#include <dbinfo.ch>

#include "sqlrdd.ch"
#include "sqlrddpp.ch"
#include "sqlodbc.ch"
#include "ord.ch"
#include "msg.ch"
#include "set.ch"
#include "sqlrddsetup.ch"
#ifdef __XHARBOUR__
#include "hbxml.ch" // Culik added to support arrays as xml
#else
#include "srxml.ch" // Culik added to support arrays as xml
#endif

#define DUPL_IND_DETECT                .F.
#define SQLRDD_LEARNING_REPETITIONS     5

#define SR_DBQUALIFYM(arg) '"' + lower(arg) + '"'

Static s_nMininumVarchar2Size := 31

//----------------------------------------------------------------------------//

CLASS SR_WORKAREA FROM SR_BASE_WORKAREA

   // SQL Methods

   METHOD GetNextRecordNumber()

   METHOD IniFields(lReSelect, lLoadCache, aInfo)
   METHOD Refresh(lGoCold)
   METHOD GetBuffer(lClean, nCache)
   METHOD SolveSQLFilters(cAliasSQL)
   METHOD SolveRestrictors()
   METHOD Default()
   METHOD UpdateCache(aResultSet)
   METHOD lCanICommitNow()
   METHOD WriteBuffer(lInsert, aBuffer)
   METHOD QuotedNull(uData, trim, nLen, nDec, nTargetDB, lNull, lMemo)
   METHOD Quoted(uData, trim, nLen, nDec, nTargetDB, lSynthetic)
   METHOD CheckCache(oWorkArea)
   METHOD WhereEqual()
   METHOD Normalize(nDirection)
   METHOD SkipRawCache(nToSkip)
   METHOD Stabilize()
   METHOD FirstFetch(nDirection)
   METHOD OrderBy(nOrder, lAscend, lRec)
   METHOD ReadPage(nDirection, lWasDel)
   METHOD WhereMajor()       // Retrieves an SQL/WHERE Major or equal the currente record
   METHOD WhereMinor()       // Retrieves an SQL/WHERE Minor or equal the currente record
   //METHOD WhereVMajor()       // Retrieves an SQL/WHERE Major or equal the currente record (Synthetic Virtual Index)
   METHOD WhereVMajor(cQot)
   //METHOD WhereVMinor()       // Retrieves an SQL/WHERE Minor or equal the currente record (Synthetic Virtual Index)
   METHOD WhereVMinor(cQot)
   //METHOD WherePgsMajor(aQuotedCols)    // Retrieves an SQL/WHERE Major or equal the currente record
   METHOD WherePgsMajor(aQuotedCols, lPartialSeek)
   METHOD WherePgsMinor(aQuotedCols)    // Retrieves an SQL/WHERE Minor or equal the currente record
   METHOD CanUseRowCompare(aQuot)       // .T. when the OR/UNION expansion can be replaced by a row comparison
   METHOD RowCompareWhere(aQuot, cOper) // (col1, col2, ...) >= (val1, val2, ...)
   METHOD EnsureKeyColumnsNotNull(aCols) // key columns become NOT NULL DEFAULT ''/0 at index creation
   // METHOD sqlKeyCompare(uKey)                       C level implemented - reads from ::aInfo
   METHOD ParseIndexColInfo(cSQL)

   // Expression index support (PostgreSQL native expression indexes)

   METHOD CanOpenExpressionIndex()      // .T. when this workarea can OPEN expression indexes
   METHOD CanUseExpressionIndex()       // .T. when this workarea can CREATE expression indexes
   METHOD ParseIndexComponents(cExpr)   // xBase index key => array of components or NIL
   METHOD BuildIndexComponent(cItem)    // one component => column name, component array or NIL
   METHOD IndexFieldSQL(aFld)           // SQL expression (or qualified column) of a component
   METHOD IndexFieldVal(aFld)           // current buffer value of a component (client side transform)
   METHOD IndexFieldType(aFld)          // component type ("C" for expressions)
   METHOD IndexFieldLen(aFld)           // component length
   METHOD IndexFieldDec(aFld)           // component decimals
   METHOD IndexFieldNul(aFld)           // component nullability (.F. for expressions)
   METHOD HasExpressionOrder()          // .T. when the active order has expression components

   METHOD ParseForClause(cFor)
   METHOD OrdSetForClause(cFor, cForxBase)
   METHOD ConvType(cData, cType, lPartialSeek, nThis, lLike)

   METHOD LoadRegisteredTags()

   METHOD LockTable(lCheck4ExcLock, lFLock) //METHOD LockTable(lCheck)
   METHOD UnlockTable(lClosing) //METHOD UnlockTable()

   // Table maintanance stuff

   METHOD AlterColumns(aCreate, lDisplayErrorMessage, lBakcup)
   //This is an new method for direct alter column
   METHOD AlterColumnsDirect(aCreate, lDisplayErrorMessage, lBakcup, aRemove)
   METHOD DropColumn(cColumn, lDisplayErrorMessage, lRemoveFromWA)
   METHOD DropColRules(cColumn, lDisplayErrorMessage, aDeletedIndexes)
   METHOD AddRuleNotNull(cColumn)
   METHOD DropRuleNotNull(cColumn)

   METHOD DropConstraint(cTable, cConstraintName, lFKs, cConstrType)
   METHOD CreateConstraint(cSourceTable, aSourceColumns, cTargetTable, aTargetColumns, cConstraintName)

   // Historic functionality specific methods

   //METHOD HistExpression(cAlias, cAlias)
   METHOD HistExpression(n, cAlias)

   METHOD LineCount(lMsg) //METHOD LineCount()
   METHOD CreateOrclFunctions(cOwner, cFileName)

   METHOD sqlOpenAllIndexes()
   METHOD IncludeAllMethods()

   // Workarea methods reflexion

   METHOD sqlGoBottom()
   METHOD sqlGoPhantom()
   METHOD sqlGoTo(uRecord, lNoOptimize)
   METHOD sqlGoTop()
   METHOD sqlSeek(uKey, lSoft, lLast)
   METHOD sqlDeleteRec()
   METHOD sqlFlush()
   METHOD sqlGetValue(nField)
   METHOD sqlGoCold()                     // NOT called from SQLRDD1.C
   METHOD sqlRecall()
   METHOD sqlClose()
   METHOD sqlCreate(aStruct, cFileName, cAlias, nArea)
   METHOD sqlOpenArea(cFileName, nArea, lShared, lReadOnly, cAlias, nDBConnection)
   METHOD sqlPack()
   METHOD sqlZap()
   METHOD sqlOrderListAdd(cBagName, cTag)
   METHOD sqlOrderCreate(cIndexName, cColumns, cTag, cConstraintName, cTargetTable, aTargetColumns, lEnable)
   METHOD sqlClearFilter()
   METHOD sqlClearScope()
   METHOD sqlSetFilter(cFilter)
   METHOD sqlSetScope(nType, uValue)
   METHOD sqlLock(nType, uRecord)
   METHOD sqlUnLock(uRecord)

   METHOD SetBOF()
   METHOD sqlKeyCount(lFilters)
   METHOD GetSyntheticVirtualExpr(aExpr, cAlias)
   METHOD GetSelectList()

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlSetFilter(cFilter)

   Local cExpr
#ifdef NG_DEVELOPMENT
   Local oParser
   Local oTranslator
#endif

   cExpr := ::ParseForClause(cFilter)

   // Try it

   IF ::oSql:oSqlTransact:Exec("SELECT A.* FROM " + ::cQualifiedTableName + " A WHERE 0 = 1 AND (" + cExpr + ")", .F.) == SQL_SUCCESS
      ::cFilter := cExpr
      ::Refresh()
      ::oSql:oSqlTransact:Commit()
      Return SQL_SUCCESS
   ENDIF

#ifdef NG_DEVELOPMENT
   // Try with Maxime parser
   oParser := SR_ConditionParser():New(::cAlias)
   oTranslator := SR_MSSQLExpressionTranslator():New(::cAlias, .F., .T.)
   cExpr := oTranslator:GetTranslation(oParser:Parse(cFilter)):cSQLCondition

   IF ::oSql:oSqlTransact:Exec("SELECT A.* FROM " + ::cQualifiedTableName + " A WHERE 0 = 1 AND (" + cExpr + ")", .F.) == SQL_SUCCESS
      ::cFilter := cExpr
      ::Refresh()
      ::oSql:oSqlTransact:Commit()
      Return SQL_SUCCESS
   ENDIF
#endif

   ::oSql:oSqlTransact:Commit()

Return SQL_ERROR

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlClearFilter()

   ::cFilter := ""
   ::Refresh()

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:GetSelectList()

   Local i
   Local nLen := Len(::aFields)
   Local cSelectList := " "
   Local nFeitos := 0
   Local aInd

   IF ::lCollectingBehavior .OR. ::lAllColumnsSelected
      IF SR_getUseXmlField()
      ELSE
         AEval(::aFields, {|x, i|HB_SYMBOL_UNUSED(x), ::aFields[i, SR_FIELD_ENUM] := i})
         Return " A.* "
      ENDIF
   ENDIF

   IF ::hnDeleted > 0
      ::aSelectList[::hnDeleted] := 1
   ENDIF
   ::aSelectList[::hnRecno] := 1

   // Current order fields should be added to select list

   IF ::aInfo[SR_AINFO_INDEXORD] > 0
      aInd := ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS]
      For i := 1 To Len(aInd)
         ::aSelectList[aInd[i, 2]] := 1
      Next i
   ENDIF

   For i := 1 To nLen
      IF ::aSelectList[i] == 1
         nFeitos++
         cSelectList += IIf(nFeitos > 1, ", A.", "A.") + SR_DBQUALIFYM(::aNames[i])
         IF ::aFields[i, SR_FIELD_DOMAIN] == SQL_LONGVARCHARXML
            cSelectList += "::varchar"
         ENDIF

         ::aFields[i, SR_FIELD_ENUM] := nFeitos
      ELSE
         ::aFields[i, SR_FIELD_ENUM] := 0
      ENDIF
   Next i

   IF nFeitos == nLen
      IF SR_getUseXmlField()
      ELSE
         cSelectList := " A.* "
         ::lAllColumnsSelected := .T.
      ENDIF
   ENDIF

Return cSelectList + " "

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlGetValue(nField)

   Local aRet := {NIL}
   Local lOldIndex

   IF ::aInfo[SR_AINFO_DETECT1_COUNT] > SQLRDD_LEARNING_REPETITIONS
      ::lAllColumnsSelected := .T.
      ::sqlGoTo(::aInfo[SR_AINFO_RECNO], .T.)
      Return ::aLocalBuffer[nField]
   ENDIF

   IF ::oSql:Execute("SELECT " + SR_DBQUALIFYM(::aNames[nField]) + ;
      " FROM " + ::cQualifiedTableName + ::WhereEqual()) == SQL_SUCCESS

      lOldIndex := ::aFields[nField, SR_FIELD_ENUM]
      ::aFields[nField, SR_FIELD_ENUM] := 1

      IF ::oSql:Fetch(NIL, .F., {::aFields[nField]}) == SQL_SUCCESS
         ::oSql:GetLine({::aFields[nField]}, .F., @aRet)
         IF aRet[1] != NIL
            ::aLocalBuffer[nField] := aRet[1]
            IF ::aInfo[SR_AINFO_NPOSCACHE] > 0 .AND. ::aCache[::aInfo[SR_AINFO_NPOSCACHE]] != NIL .AND. Len(::aCache[::aInfo[SR_AINFO_NPOSCACHE]]) > 0
               ::aCache[::aInfo[SR_AINFO_NPOSCACHE], nField] := aRet[1]
               IF ::aInfo[SR_AINFO_DETECT1_LASTRECNO] != ::aInfo[SR_AINFO_RECNO]
                  ::aInfo[SR_AINFO_DETECT1_COUNT] ++
                  ::aInfo[SR_AINFO_DETECT1_LASTRECNO] := ::aInfo[SR_AINFO_RECNO]
               ENDIF
            ENDIF
         ENDIF
      ENDIF

      ::aFields[nField, SR_FIELD_ENUM] := lOldIndex

   ENDIF

Return aRet[1]

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:SolveRestrictors()

   Local cRet := ""

   IF !Empty(::cFor)
      cRet += "(" + ::cFor + ")"
   ENDIF

   IF !::lDisableFlts
      IF !Empty(::cFilter)
         cRet := "(" + ::cFilter + ")"
      ENDIF
      IF !Empty(::cScope)
         IF !Empty(cRet)
            cRet += " AND "
         ENDIF
         cRet += "(" + ::cScope + ")"
      ENDIF
      IF !Empty(::cFltUsr)
         IF !Empty(cRet)
            cRet += " AND "
         ENDIF
         cRet += "(" + ::cFltUsr + ")"
      ENDIF
      IF ::aInfo[SR_AINFO_INDEXORD] > 0 .AND. (!Empty(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_SCOPE_SQLEXPR]))
         IF !Empty(cRet)
            cRet += " AND "
         ENDIF
         cRet += "(" + ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_SCOPE_SQLEXPR] + ") "
      ENDIF
      IF ::lHistoric .AND. ::lHistEnable
         IF !Empty(cRet)
            cRet += " AND "
         ENDIF
         cRet += ::HistExpression()
      ENDIF
     IF Len(::aRecnoFilter) > 0
         IF !Empty(cRet)
            cRet += " OR  "
         ENDIF
         cRet += ::RecnoExpr()
     ENDIF
   ENDIF
#if 0
   IF SR_UseDeleteds() .AND. set(_SET_DELETED)
      IF !Empty(cRet)
         cRet += " AND "
      ENDIF
      cRet += " (" + SR_DBQUALIFYM(::cDeletedName) + " IS NULL  OR "  + SR_DBQUALIFYM(::cDeletedName)  + " != " + IIf(::nTCCompat > 0, "'*'", "'T'") + " ) "
   ENDIF
#endif

Return cRet

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:GetSyntheticVirtualExpr(aExpr, cAlias)

   Local cRet := ""
   Local cColName
   Local nPos

   DEFAULT cAlias TO ""

   IF !Empty(cAlias)
      cAlias += "."
   ENDIF

   For Each cColName In aExpr
      nPos := AScan(::aNames, {|x|x == Upper(cColName)})
      IF nPos <= 0
         ::RunTimeErr("31", SR_Msg(31) + cColName + " Table : " + ::cFileName)
         Exit
      ELSE
         IF !Empty(cRet)
            cRet += "||"
         ENDIF
         Switch ::aFields[nPos, SR_FIELD_TYPE]
         Case "C"
            cRet += "RPAD(NVL(" + cAlias + ::aFields[nPos, SR_FIELD_NAME] + ",' ')," + AllTrim(Str(::aFields[nPos, SR_FIELD_LEN], 5)) + ")"
            Exit
         Case "D"
            cRet += "TO_CHAR(" + cAlias + ::aFields[nPos, SR_FIELD_NAME] + ",'YYYYMMDD')"
            Exit
         Case "N"
            cRet += "SUBSTR(TO_CHAR(NVL(" + cAlias + ::aFields[nPos, SR_FIELD_NAME] + ",0),'" + ;
               replicate("9", ::aFields[nPos, SR_FIELD_LEN] - ::aFields[nPos, SR_FIELD_DEC] - 1 - IIf(::aFields[nPos, SR_FIELD_DEC] > 0, 1, 0)) + ;
               "0" + IIf(::aFields[nPos, SR_FIELD_DEC] > 0, "." + replicate("9", ::aFields[nPos, SR_FIELD_DEC]), "") + "'),2," + ;
               Str(::aFields[nPos, SR_FIELD_LEN]) + ")"
            Exit
         SR_OTHERWISE
            ::RunTimeErr("31", SR_Msg(31) + cColName + "(2) Table : " + ::cFileName)
         EndSwitch
      ENDIF
   Next

Return cRet

//----------------------------------------------------------------------------//
//
// Expression index support
//
// Index keys built with translatable Harbour functions (UPPER, SUBSTR, LEFT,
// STRZERO) are mapped to native PostgreSQL expression indexes instead of the
// classic synthetic INDKEY_ column. Only keys using non translatable (user
// defined) functions still create the extra column.
//
// A translated component is stored in INDEX_FIELDS as:
//    {cXBaseExpr, nFieldPos, cSqlExpr, cType, nLen, bClientTransform}
// while plain column components keep the original {cName, nFieldPos} format.
//
// All SQL expressions produce TRIMMED text ("rtrim(...)") because ::Quoted()
// always trims character values, so equality comparisons stay consistent.
//
//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:CanOpenExpressionIndex()   // opening never depends on SR_GetExpressionIndex()

// The SQLEX RDD consumes expression components at C level: the SKIP/SEEK
// engine (sqlex1/2/3.c) uses the component SQL expression in the generated
// statements and binds the value transformed by the client side codeblock

Return .T.

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:CanUseExpressionIndex()    // creating new expression indexes

Return ::CanOpenExpressionIndex() .AND. SR_GetExpressionIndex()

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:ParseIndexComponents(cExpr)

   Local aParts := {}
   Local aComps := {}
   Local nDepth := 0
   Local cPart := ""
   Local c
   Local i
   Local uComp

   IF Empty(cExpr)
      Return NIL
   ENDIF

   // Split the key expression on "+" at parenthesis level zero

   For i := 1 To Len(cExpr)
      c := SubStr(cExpr, i, 1)
      Do Case
      Case c == "("
         nDepth++
         cPart += c
      Case c == ")"
         nDepth--
         cPart += c
      Case c == "+" .AND. nDepth == 0
         AAdd(aParts, cPart)
         cPart := ""
      Otherwise
         cPart += c
      EndCase
   Next i

   IF !Empty(AllTrim(cPart))
      AAdd(aParts, cPart)
   ENDIF

   IF nDepth != 0 .OR. Len(aParts) == 0
      Return NIL
   ENDIF

   For i := 1 To Len(aParts)

      IF "->" $ aParts[i]   // relations are not supported in expression indexes
         Return NIL
      ENDIF

      uComp := ::BuildIndexComponent(aParts[i])

      IF uComp == NIL
         Return NIL
      ENDIF

      IF HB_IsChar(uComp) .AND. AScan(::aNames, {|x|x == uComp}) == 0
         Return NIL     // unknown identifier, let the synthetic index handle it
      ENDIF

      AAdd(aComps, uComp)

   Next i

   // At least one component must be a real expression, otherwise the
   // regular column index path already handles the key

   IF AScan(aComps, {|x|HB_IsArray(x)}) == 0
      Return NIL
   ENDIF

Return aComps

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:BuildIndexComponent(cItem)

   Local cFunc
   Local cArgs
   Local aArgs
   Local cCol
   Local nPos
   Local nFldLen
   Local nStart
   Local nCount
   Local nZLen
   Local nZDec
   Local nParen
   Local cSql
   Local i

   cItem := Upper(AllTrim(cItem))
   nParen := At("(", cItem)

   IF nParen == 0
      Return cItem      // plain column name
   ENDIF

   IF Right(cItem, 1) != ")"
      Return NIL
   ENDIF

   cFunc := AllTrim(Left(cItem, nParen - 1))
   cArgs := SubStr(cItem, nParen + 1, Len(cItem) - nParen - 1)

   IF "(" $ cArgs        // nested functions not supported
      Return NIL
   ENDIF

   aArgs := HB_ATokens(cArgs, ",")
   For i := 1 To Len(aArgs)
      aArgs[i] := AllTrim(aArgs[i])
   Next i

   // Functions that sort exactly like their column argument map to the
   // plain column, keeping the regular multi column index behavior

   Do Case
   Case cFunc == "STR" .OR. cFunc == "DTOS" .OR. cFunc == "TTOS"
      IF Len(aArgs) >= 1 .AND. !Empty(aArgs[1])
         Return aArgs[1]
      ENDIF
      Return NIL
   Case cFunc == "RECNO"
      Return ::cRecnoName
   Case cFunc == "DELETED"
      IF ::hnDeleted > 0
         Return ::cDeletedName
      ENDIF
      Return NIL
   EndCase

   IF Len(aArgs) < 1 .OR. Empty(aArgs[1])
      Return NIL
   ENDIF

   cCol := aArgs[1]
   nPos := AScan(::aNames, {|x|x == cCol})

   IF nPos == 0
      Return NIL
   ENDIF

   nFldLen := ::aFields[nPos, SR_FIELD_LEN]

   Do Case
   Case cFunc == "UPPER"

      IF ::aFields[nPos, SR_FIELD_TYPE] != "C" .OR. Len(aArgs) != 1
         Return NIL
      ENDIF

      cSql := "rtrim(upper(coalesce(A." + SR_DBQUALIFYM(cCol) + ",'')))"

      Return {cItem, nPos, cSql, "C", nFldLen, IdxBlkUpper()}

   Case cFunc == "SUBSTR" .OR. cFunc == "LEFT"

      IF ::aFields[nPos, SR_FIELD_TYPE] != "C"
         Return NIL
      ENDIF

      IF cFunc == "LEFT"
         IF Len(aArgs) != 2
            Return NIL
         ENDIF
         nStart := 1
         nCount := Val(aArgs[2])
      ELSE
         IF Len(aArgs) < 2 .OR. Len(aArgs) > 3
            Return NIL
         ENDIF
         nStart := Val(aArgs[2])
         nCount := IIf(Len(aArgs) == 3, Val(aArgs[3]), nFldLen - Val(aArgs[2]) + 1)
      ENDIF

      IF nStart < 1 .OR. nCount < 1
         Return NIL
      ENDIF

      cSql := "rtrim(substr(rpad(coalesce(A." + SR_DBQUALIFYM(cCol) + ",'')," + ;
              LTrim(Str(nFldLen)) + ")," + LTrim(Str(nStart)) + "," + LTrim(Str(nCount)) + "))"

      Return {cItem, nPos, cSql, "C", nCount, IdxBlkSubStr(nStart, nCount, nFldLen)}

   Case cFunc == "STRZERO"

      IF ::aFields[nPos, SR_FIELD_TYPE] != "N" .OR. Len(aArgs) < 2 .OR. Len(aArgs) > 3
         Return NIL
      ENDIF

      nZLen := Val(aArgs[2])
      nZDec := IIf(Len(aArgs) == 3, Val(aArgs[3]), 0)

      IF nZLen < 1 .OR. nZDec < 0 .OR. (nZDec > 0 .AND. nZLen < nZDec + 2)
         Return NIL
      ENDIF

      // round(numeric, d)::text keeps d decimal places, so lpad() zero fills
      // exactly like StrZero() (negative values are not supported)

      cSql := "lpad(round(coalesce(A." + SR_DBQUALIFYM(cCol) + ",0)," + ;
              LTrim(Str(nZDec)) + ")::text," + LTrim(Str(nZLen)) + ",'0')"

      Return {cItem, nPos, cSql, "C", nZLen, IdxBlkStrZero(nZLen, nZDec)}

   EndCase

Return NIL

//----------------------------------------------------------------------------//

Static Function IdxBlkUpper()

Return {|u|RTrim(Upper(IIf(u == NIL, "", u)))}

//----------------------------------------------------------------------------//

Static Function IdxBlkSubStr(nStart, nCount, nFldLen)

Return {|u|RTrim(SubStr(PadR(IIf(u == NIL, "", u), nFldLen), nStart, nCount))}

//----------------------------------------------------------------------------//

Static Function IdxBlkStrZero(nZLen, nZDec)

Return {|u|StrZero(Round(IIf(u == NIL, 0, u), nZDec), nZLen, nZDec)}

//----------------------------------------------------------------------------//

Static Function IdxBlkPad(bXForm, nLen)   // pads the transformed value back to the component width (seek found check)

Return {|u|PadR(Eval(bXForm, u), nLen)}

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:IndexFieldSQL(aFld)

   IF Len(aFld) >= SR_IDXFLD_SQL .AND. aFld[SR_IDXFLD_SQL] != NIL
      Return aFld[SR_IDXFLD_SQL]
   ENDIF

Return "A." + SR_DBQUALIFYM(::aNames[aFld[SR_IDXFLD_POS]])

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:IndexFieldVal(aFld)

   IF Len(aFld) >= SR_IDXFLD_XFORM .AND. aFld[SR_IDXFLD_XFORM] != NIL
      Return Eval(aFld[SR_IDXFLD_XFORM], ::aLocalBuffer[aFld[SR_IDXFLD_POS]])
   ENDIF

Return ::aLocalBuffer[aFld[SR_IDXFLD_POS]]

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:IndexFieldType(aFld)

   IF Len(aFld) >= SR_IDXFLD_TYPE .AND. aFld[SR_IDXFLD_TYPE] != NIL
      Return aFld[SR_IDXFLD_TYPE]
   ENDIF

Return ::aFields[aFld[SR_IDXFLD_POS], SR_FIELD_TYPE]

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:IndexFieldLen(aFld)

   IF Len(aFld) >= SR_IDXFLD_LEN .AND. aFld[SR_IDXFLD_LEN] != NIL
      Return aFld[SR_IDXFLD_LEN]
   ENDIF

Return ::aFields[aFld[SR_IDXFLD_POS], SR_FIELD_LEN]

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:IndexFieldDec(aFld)

   IF Len(aFld) >= SR_IDXFLD_SQL .AND. aFld[SR_IDXFLD_SQL] != NIL
      Return 0
   ENDIF

Return ::aFields[aFld[SR_IDXFLD_POS], SR_FIELD_DEC]

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:IndexFieldNul(aFld)

   IF Len(aFld) >= SR_IDXFLD_SQL .AND. aFld[SR_IDXFLD_SQL] != NIL
      Return .F.
   ENDIF

Return ::aFields[aFld[SR_IDXFLD_POS], SR_FIELD_NULLABLE]

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:HasExpressionOrder()

   Local aFld

   IF ::aInfo[SR_AINFO_INDEXORD] > 0 .AND. ::aInfo[SR_AINFO_INDEXORD] <= Len(::aIndex)
      For Each aFld In ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS]
         IF Len(aFld) >= SR_IDXFLD_SQL .AND. aFld[SR_IDXFLD_SQL] != NIL
            Return .T.
         ENDIF
      Next
   ENDIF

Return .F.

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:LoadRegisteredTags()

   Local aInd
   Local cLast := "##"
   Local lCDXCompat := .F.
   Local aRet
   Local aThisIndex
   Local aCols
   Local i

   ASize(::aIndexMgmnt, 0)
   ::oSql:Exec("SELECT TABLE_,SIGNATURE_,IDXNAME_,IDXKEY_,IDXFOR_,IDXCOL_,TAG_,TAGNUM_ FROM " + SR_GetToolsOwner() + "SR_MGMNTINDEXES WHERE TABLE_ = '" + Upper(::cFileName) + "' ORDER BY IDXNAME_, TAGNUM_", .F., .T., @::aIndexMgmnt)

   For Each aInd In ::aIndexMgmnt
      ASize(aInd, SR_INDEXMAN_SIZE)
      IF SubStr(aInd[SR_INDEXMAN_IDXKEY], 4, 1) == "@"
         aInd[SR_INDEXMAN_IDXKEY] := SubStr(aInd[SR_INDEXMAN_IDXKEY], 5)
      ENDIF
      // IDXCOL_ is CHAR(3), but a driver may return character values space
      // padded to the width it reports for the column. Trim it here: the
      // INDKEY_nnn name is built by concatenation and the padding would make
      // it stop matching the column names in ::aNames
      aInd[SR_INDEXMAN_COLUMNS] := AllTrim(aInd[SR_INDEXMAN_COLUMNS])
      IF !Empty(aInd[SR_INDEXMAN_COLUMNS])
         aInd[SR_INDEXMAN_KEY_CODEBLOCK] := &("{|| SR_Val2Char(" + AllTrim(aInd[SR_INDEXMAN_IDXKEY]) + ") + Str(RecNo(),15) }")
         aInd[SR_INDEXMAN_SYNTH_COLPOS] := AScan(::aNames, "INDKEY_" + aInd[SR_INDEXMAN_COLUMNS])     // Make life easier in odbcrdd2.c
      ELSE
         aInd[SR_INDEXMAN_KEY_CODEBLOCK] := &("{|| " + AllTrim(aInd[SR_INDEXMAN_IDXKEY]) + " }")
      ENDIF
      aInd[SR_INDEXMAN_IDXNAME] := AllTrim(aInd[SR_INDEXMAN_IDXNAME])
      aInd[SR_INDEXMAN_TAG] := AllTrim(aInd[SR_INDEXMAN_TAG])
      IF SubStr(aInd[SR_INDEXMAN_FOR_EXPRESS], 1, 1) == "#"
         aInd[SR_INDEXMAN_FOR_CODEBLOCK] := &("{|| if(" + AllTrim(SubStr(aInd[SR_INDEXMAN_FOR_EXPRESS], 5)) + ",'T','F') }")     // FOR clause codeblock
         aInd[SR_INDEXMAN_FOR_COLPOS] := AScan(::aNames, "INDFOR_" + SubStr(aInd[SR_INDEXMAN_FOR_EXPRESS], 2, 3))   // Make life easier in odbcrdd2.c
      ENDIF
      // If there is no more than one occourrence of same index bag name,
      // for sure we are dealing with CDX compatible application
      IF cLast == aInd[SR_INDEXMAN_IDXNAME]
         lCDXCompat := .T.
      ENDIF
      cLast := aInd[SR_INDEXMAN_IDXNAME]
   Next

   IF SR_GetlUseDBCatalogs()
      aRet := {}
      ::oSql:oSqlTransact:Exec("SELECT DISTINCT cls.oid, cls.relname as idxname FROM pg_index idx JOIN pg_class cls ON cls.oid=indexrelid JOIN pg_class tab ON tab.oid=indrelid WHERE tab.relname = '" + Lower(::cFileName) + "' order by idxname", .F., .T., @aRet)
      ::oSql:oSqlTransact:Commit()
      For Each aInd In aRet
         aThisIndex := Array(SR_INDEXMAN_SIZE)
         aThisIndex[SR_INDEXMAN_TABLE] := ::cFileName
         aThisIndex[SR_INDEXMAN_SIGNATURE] := "DBCATALOG"
         aThisIndex[SR_INDEXMAN_IDXNAME] := Upper(RTrim(aInd[2]))

         IF Right(aThisIndex[SR_INDEXMAN_IDXNAME], 4) == "_UNQ"
            Loop
         ENDIF

         aThisIndex[SR_INDEXMAN_IDXKEY] := ""
         aCols := {}
         For i := 1 To 20
            ::oSql:oSqlTransact:Exec("SELECT pg_get_indexdef(" + Str(aInd[1]) + "," + Str(i, 2) + ",true)", .F., .T., @aCols)
            ::oSql:oSqlTransact:Commit()
            IF Len(aCols) > 0 .AND. !Empty(aCols[1, 1])
               aCols[1, 1] := Upper(AllTrim(aCols[1, 1]))
               IF aCols[1, 1] == ::cRecnoName .OR. aCols[1, 1] == "R_E_C_N_O_" .AND. i == 1
                  Exit
               ENDIF
               aThisIndex[SR_INDEXMAN_IDXKEY] += IIf(i > 1, "," + Chr(34), Chr(34)) + aCols[1, 1] + Chr(34)
               IF aCols[1, 1] == ::cRecnoName .OR. aCols[1, 1] == "R_E_C_N_O_"
                  Exit
               ENDIF
            ELSE
               Exit
            ENDIF
         Next i
         IF !Empty(aThisIndex[SR_INDEXMAN_IDXKEY])
            aThisIndex[SR_INDEXMAN_FOR_EXPRESS] := ""
            aThisIndex[SR_INDEXMAN_COLUMNS] := ""
            aThisIndex[SR_INDEXMAN_TAG] := Upper(RTrim(aInd[2]))
            aThisIndex[SR_INDEXMAN_TAGNUM] := StrZero(SR_ENUMINDEX(aInd), 6)
            aThisIndex[SR_INDEXMAN_KEY_CODEBLOCK] := &("{|| " + aThisIndex[SR_INDEXMAN_IDXKEY] + " }")
            aThisIndex[SR_INDEXMAN_SYNTH_COLPOS] := 0
            aThisIndex[SR_INDEXMAN_FOR_COLPOS] := 0
            AAdd(::aIndexMgmnt, aThisIndex)
         ENDIF
      Next
   ENDIF

   IF !lCDXCompat
      // If not CDX, orders should be added by creation order
      ASort(::aIndexMgmnt, , , {|x, y|x[SR_INDEXMAN_TAGNUM] < y[SR_INDEXMAN_TAGNUM]})
   ENDIF

//   ::aConstrMgmnt := {}
//   ::oSql:Exec("SELECT SOURCETABLE_ , SOURCECOLUMNS_, CONSTRTYPE_, TARGETTABLE_, TARGETCOLUMNS_, CONSTRNAME_ FROM " + SR_GetToolsOwner() + "SR_MGMNTCONSTRAINTS WHERE SOURCETABLE_ = '" + Upper(::cFileName) + "' ORDER BY CONSTRNAME_", .F., .T., @::aConstrMgmnt)

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:GetNextRecordNumber()

   Local nRet

   IF ::lQuickAppend
      Return ::aInfo[SR_AINFO_RCOUNT] + 1
   ENDIF

   IF !::oSql:lUseSequences .OR. !::lUseSequences
      nRet := Eval(SR_GetNextRecordBlock(), Self)
   ELSE
      nRet := ::aInfo[SR_AINFO_RCOUNT] + 1
   ENDIF

Return nRet

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:ParseIndexColInfo(cSQL)

   Local i
   Local nLen
   Local aQuot
   Local cOut := ""
   Local nIndexCol
   Local cFieldName
   Local cType
   Local lNull

   IF ::aInfo[SR_AINFO_INDEXORD] == 0
      Return cSQL
   ENDIF

   nLen := Len(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS])
   aQuot := Array(nLen)

   For i := 1 To nLen
      aQuot[i] := ::QuotedNull(::aLocalBuffer[::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i, 2]], .T., , , , ::aFields[::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i, 2], SR_FIELD_NULLABLE])
   Next i

   nLen := Len(cSql)
   cOut := Left(cSql, 11)

   For i := 12 To nLen
      IF SubStr(cSql, i, 1) == "@"

         nIndexCol := Val(SubStr(cSql, i + 2, 1)) + 1  // This is ZERO-base

         IF aQuot[nIndexCol] == "NULL"  // This 90% of the problem from 1% of the cases

            cType := ::aFields[::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, nIndexCol, 2], SR_FIELD_TYPE]

            IF cType == "N"

               cFieldName := "A." + SR_DBQUALIFYM(::aNames[::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, nIndexCol, 2]])

               Switch SubStr(cSql, i + 1, 1)
               Case "1"  // >
                  cOut := ShiftLeftAddParentesis(cOut) + " IS NOT NULL AND " + cFieldName + " > 0 )"
                  Exit
               Case "2"  // =
                  cOut := ShiftLeftAddParentesis(cOut) + " IS NULL OR " + cFieldName + " = 0 )"
                  Exit
               Case "3"  // >=
                  cOut := ShiftLeftAddParentesis(cOut) + " IS NULL OR " + cFieldName + " >= 0 )"
                  Exit
               Case "4"  // <
                  cOut := ShiftLeftAddParentesis(cOut) + " IS NOT NULL AND " + cFieldName + " < 0 )"
                  Exit
               Case "6"  // <=
                  cOut := ShiftLeftAddParentesis(cOut) + " IS NULL OR " + cFieldName + " < 0 )"
               EndSwitch
            ELSE
               Switch SubStr(cSql, i + 1, 1)
               Case "1"  // >
                  cOut += "IS NOT NULL"
                  Exit
               Case "2"  // =
                  cOut += "IS NULL"
                  Exit
               Case "3"  // >=
                  cOut := ShiftLeft(cOut) + " 1 = 1 "
                  Exit
               Case "4"  // <
                  cOut := ShiftLeft(cOut) + " 1 = 0 "
                  Exit
               Case "6"  // <=
                  cOut += " IS NULL"
               EndSwitch
            ENDIF
         ELSE
            lNull := ::aFields[::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, nIndexCol, 2], SR_FIELD_NULLABLE]

            Switch SubStr(cSql, i + 1, 1)
            Case "1"  // >
               cOut += " > " + aQuot[nIndexCol]
               Exit
            Case "2"  // =
               cOut += " = " + aQuot[nIndexCol]
               Exit
            Case "3"  // >=
               cOut += " >= " + aQuot[nIndexCol]
               Exit
            Case "4"  // <
               IF lNull
                  cFieldName := "A." + SR_DBQUALIFYM(::aNames[::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, nIndexCol, 2]])
                  cOut := ShiftLeftAddParentesis(cOut) + " < " + aQuot[nIndexCol] + " OR " + cFieldName + " IS NULL )"
               ELSE
                  cOut += " < " + aQuot[nIndexCol]
               ENDIF
               Exit
            Case "6"  // <=
               IF lNull
                  cFieldName := "A." + SR_DBQUALIFYM(::aNames[::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, nIndexCol, 2]])
                  cOut := ShiftLeftAddParentesis(cOut) + " <= " + aQuot[nIndexCol] + " OR " + cFieldName + " IS NULL )"
               ELSE
                  cOut += " <= " + aQuot[nIndexCol]
               ENDIF
            EndSwitch
         ENDIF
         i += 2
      ELSE
         cOut += SubStr(cSql, i, 1)
      ENDIF
   Next i

Return cOut

//----------------------------------------------------------------------------//

Static Function ShiftLeft(cSql)

   Local i := Len(cSql)

   Do While SubStr(cSql, i, 1) == " "
      i--
   EndDo
   Do While SubStr(cSql, i, 1) != " "
      i--
   EndDo
   cSql := SubStr(cSql, 1, i)

Return cSql

//----------------------------------------------------------------------------//

Static Function ShiftLeftAddParentesis(cSql)

   Local i := Len(cSql)

   Do While SubStr(cSql, i, 1) == " "
      i--
   EndDo
   Do While SubStr(cSql, i, 1) != " "
      i--
   EndDo
   cSql := SubStr(cSql, 1, i) + "(" + SubStr(cSql, i)
   i := Len(cSql)
   Do While SubStr(cSql, i, 1) == " "
      i--
   EndDo

Return cSql

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlKeyCount(lFilters)

   Local nRet := 0
   Local aRet := {}
   Local lDeleteds
   Local cSql
   Local cRet := ""

   HB_SYMBOL_UNUSED(cRet)

   DEFAULT lFilters TO .T.

   IF ::lISAM

      lDeleteds := (!Empty(::hnDeleted)) .AND. set(_SET_DELETED)

      cSql := "SELECT COUNT(" + SR_DBQUALIFYM(::cRecnoName) + ") FROM " + ::cQualifiedTableName + " A " +;
               IIf(lDeleteds, " WHERE " + SR_DBQUALIFYM(::cDeletedName) + " != " + IIf(::nTCCompat > 0, "'*'", "'T'"), "")

      IF lFilters
         cRet := ::SolveRestrictors()
         IF Len(cRet) > 0
            IF !lDeleteds
               cRet := " WHERE" + cRet
            ELSE
               cRet := " AND " + cRet
            ENDIF
            cSql += cRet
         ENDIF
      ENDIF

      cSql += IIf(::oSql:lComments, " /* dbCount() */", "")
      ::oSql:Exec(cSql, , .T., @aRet)

      IF Len(aRet) > 0
         nRet := aRet[1, 1]
      ENDIF
   ELSE
      nRet := Len(::aCache)
   ENDIF

Return nRet

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:IncludeAllMethods()

   // Any methods referenced by startSQLRDDSymbols() should be added here

   ::sqlGetValue()
   ::READPAGE()
   ::SQLGOBOTTOM()
   ::SQLGOTO()
   ::SQLGOTOP()
   ::SQLSEEK()
   ::SETBOF()
   ::SQLDELETEREC()
   ::SQLFLUSH()
   ::SQLRECALL()
   ::SQLCLOSE()
   ::SQLCREATE()
   ::SQLOPENAREA()
   ::SQLOPENALLINDEXES()
   ::SQLPACK()
   ::SQLZAP()
   ::SQLORDERLISTADD()
   ::SQLORDERLISTCLEAR()
   ::SQLORDERLISTFOCUS()
   ::SQLORDERDESTROY()
   ::SQLORDERCREATE()
   ::SQLORDERCONDITION()
   ::SQLORDERLISTNUM()
   ::SQLSETSCOPE()
   ::SQLLOCK()
   ::SQLUNLOCK()
   ::SQLDROP()
   ::SQLEXISTS()
   ::WRITEBUFFER()
   ::SQLKEYCOUNT()
   ::SQLRECSIZE()
   ::DROPCONSTRAINT()
   ::CREATECONSTRAINT()
   ::GETSYNTHETICVIRTUALEXPR()
   ::SQLSETFILTER()
   ::SQLCLEARFILTER()
   ::SQLFILTERTEXT()

   SR_Serialize1()

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:LockTable(lCheck4ExcLock, lFLock)

   Local lRet := .T.
   Local i

   IF AScan(::aExclusive, {|x|x[2] == ::cFileName}) > 0 // Table already exclusive by this application instance
      Return .T.
   ENDIF

   DEFAULT lCheck4ExcLock TO .T.
   DEFAULT lFLock TO .F.

   For i := 1 To SR_LOCKTABLE_TRIES

      IF lCheck4ExcLock

         // Step 1: Try to create a LOCK to check If someone have this table EXCLUSIVE
         // Lock format is: SR_EXCLUSIVE_TABLE_LOCK_SIGN + TableName

         lRet := SR_SetLocks(SR_EXCLUSIVE_TABLE_LOCK_SIGN + Upper(::cFileName), ::oSql, 4)

         // Step 2: If LOCK acquired, RELEASE IT and return TRUE, else LOOP

         IF lRet
            // Ok, nobody have it EXCLUSIVE !
            SR_ReleaseLocks(SR_EXCLUSIVE_TABLE_LOCK_SIGN + Upper(::cFileName), ::oSql)
         ENDIF

      ELSE

         // Try to create a LOCK to this table
         // Lock format is: SR_EXCLUSIVE_TABLE_LOCK_SIGN + TableName
         // IF LOCK acquired, return TRUE. Lock MUST be removed at workarea close

         IF lFLock
            lRet := SR_SetLocks(SR_FLOCK_TABLE_LOCK_SIGN + Upper(::cFileName), ::oSql, 4)
         ELSE
            lRet := SR_SetLocks({SR_FLOCK_TABLE_LOCK_SIGN + Upper(::cFileName), ;
               SR_EXCLUSIVE_TABLE_LOCK_SIGN + Upper(::cFileName), ;
               SR_SHARED_TABLE_LOCK_SIGN + Upper(::cFileName)}, ::oSql, 4)
         ENDIF

      ENDIF

      IF lRet
         Exit
      ENDIF

      Inkey(0.5) // wait .5 seconds before trying again
   Next i

   IF !lCheck4ExcLock .AND. lRet
      ::lTableLocked := .T.
      AAdd(::aExclusive, {::nThisArea, ::cFileName})
   ENDIF

Return lRet

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:UnlockTable(lClosing)

   Local nPos

   IF AScan(::aExclusive, {|x|x[1] == ::nThisArea}) == 0
      Return .T.
   ENDIF

   DEFAULT lClosing TO .F.

   IF !lClosing .AND. !::aInfo[SR_AINFO_SHARED]
      Return .F. // USE EXCLUSIVE cannot be released until file is closed
   ENDIF

   SR_ReleaseLocks({SR_EXCLUSIVE_TABLE_LOCK_SIGN + Upper(::cFileName), SR_FLOCK_TABLE_LOCK_SIGN + Upper(::cFileName)}, ::oSql)

   ::lTableLocked := .F.
   nPos := AScan(::aExclusive, {|x|x[1] == ::nThisArea})

   IF nPos > 0
      ADel(::aExclusive, nPos)
      ASize(::aExclusive, Len(::aExclusive) - 1)
   ENDIF

Return .T.

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:LineCount(lMsg)

   Local nRet := 0
   Local aRet := {}

   DEFAULT lMsg TO .T.

   IF ::lISAM

      IF SR_GetnLineCountResult() == 0
         ::oSql:Exec("SELECT " + SR_DBQUALIFYM(::cRecnoName) + " FROM " + ::cQualifiedTableName + " ORDER BY " + SR_DBQUALIFYM(::cRecnoName) + " DESC LIMIT 1" + IIf(::oSql:lComments, " /* Counting Records */", ""), lMsg, .T., @aRet)

         IF Len(aRet) > 0 .AND. !HB_IsNumeric(aRet[1, 1])
            ::oSql:Exec("SELECT COUNT( " + SR_DBQUALIFYM(::cRecnoName) + " ) FROM " + ::cQualifiedTableName + IIf(::oSql:lComments, " /* Counting Records */", ""), lMsg, .T., @aRet)
         ENDIF

         IF Len(aRet) > 0
            ::aInfo[SR_AINFO_RCOUNT] := aRet[1, 1]
            nRet := aRet[1, 1]
         ELSEIF ::oSql:nRetCode != SQL_SUCCESS .AND. ::oSql:nRetCode != SQL_NO_DATA_FOUND
            nRet := -1     // Error
         ENDIF
      ELSE
         nRet := SR_GetnLineCountResult()
         ::aInfo[SR_AINFO_RCOUNT] := nRet
      ENDIF
   ELSE
      nRet := Len(::aCache)
   ENDIF

   IF Empty(nRet)
      ::lEmptyTable := .T.
      ::aInfo[SR_AINFO_RECNO] := 1
      ::aInfo[SR_AINFO_RCOUNT] := 0
      ::aInfo[SR_AINFO_BOF] := .T.
      ::aInfo[SR_AINFO_EOF] := .T.
   ENDIF

Return nRet

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlOpenAllIndexes()

   Local i
   Local aCols
   Local cOrdName
   Local nPos
   Local nInd
   Local cXBase
   Local cCol
   Local nPosAt
   Local cSqlA
   Local cSqlD
   Local cColumns
   Local lSyntheticVirtual := .F.
   Local cPhysicalVIndexName
   Local uComp

   ASize(::aIndex, Len(::aIndexMgmnt))

   For nInd := 1 To Len(::aIndexMgmnt)

      IF !Empty(::aIndexMgmnt[nInd, SR_INDEXMAN_COLUMNS])
         aCols := {"INDKEY_" + AllTrim(::aIndexMgmnt[nInd, SR_INDEXMAN_COLUMNS])}
      ELSE
         aCols := &("{" + ::aIndexMgmnt[nInd, SR_INDEXMAN_IDXKEY] + "}")
         // aCols := HB_ATokens(StrTran(::aIndexMgmnt[nInd, SR_INDEXMAN_IDXKEY], Chr(34), ""), ",")
      ENDIF

      cOrdName := ::aIndexMgmnt[nInd, SR_INDEXMAN_TAG]
      cColumns := ::aIndexMgmnt[nInd, SR_INDEXMAN_IDXKEY]
      cSqlA := " ORDER BY "
      cSqlD := " ORDER BY "
      cXBase := ""

      IF Empty(cOrdName)
         cOrdName := ""
      ENDIF

      IF ::aIndexMgmnt[nInd, SR_INDEXMAN_VIRTUAL_SYNTH] != NIL
         lSyntheticVirtual := .T.
         cPhysicalVIndexName := ::aIndexMgmnt[nInd, SR_INDEXMAN_VIRTUAL_SYNTH]
      ELSE
         cPhysicalVIndexName := NIL
      ENDIF

      ::aIndex[nInd] := {"", "", {}, "", "", "", NIL, NIL, cOrdName, cColumns, , , , , , 0, SubStr(::aIndexMgmnt[nInd, SR_INDEXMAN_SIGNATURE], 19, 1) == "D", cPhysicalVIndexName, , , ::aIndexMgmnt[nInd, SR_INDEXMAN_IDXNAME]}
      ::aIndex[nInd, SR_AINDEX_INDEX_FIELDS] := Array(Len(aCols))

      For i := 1 To Len(aCols)

         IF HB_IsChar(aCols[i]) .AND. "(" $ aCols[i]

            // Expression index component (UPPER/SUBSTR/LEFT/STRZERO/...)

            IF !::CanOpenExpressionIndex()
               ::RunTimeErr("18", SR_Msg(18) + aCols[i] + " Table : " + ::cFileName + ;
                  " (index uses a PostgreSQL expression key;" + ;
                  " it can only be opened on a PostgreSQL connection)")
               Return 0    // error exit
            ENDIF

            uComp := ::BuildIndexComponent(aCols[i])

            IF HB_IsArray(uComp)
               IF ::osql:lPostgresql8
                  cSqlA += " " + uComp[SR_IDXFLD_SQL] + " NULLS FIRST,"
                  cSqlD += " " + uComp[SR_IDXFLD_SQL] + " DESC NULLS LAST,"
               ELSE
                  cSqlA += " " + uComp[SR_IDXFLD_SQL] + ","
                  cSqlD += " " + uComp[SR_IDXFLD_SQL] + " DESC,"
               ENDIF
               cXBase += uComp[SR_IDXFLD_NAME] + " + "
               ::aIndex[nInd, SR_AINDEX_INDEX_FIELDS, i] := uComp
               Loop
            ELSEIF HB_IsChar(uComp)
               aCols[i] := uComp       // STR()/DTOS() map to the plain column
            ELSE
               ::RunTimeErr("18", SR_Msg(18) + aCols[i] + " Table : " + ::cFileName)
               Return 0    // error exit
            ENDIF

         ENDIF

         nPosAt := At(aCols[i], " ")

         IF nPosAt == 0
            cCol := aCols[i]
         ELSE
            cCol := SubStr(aCols[i], 1, nPosAt)
         ENDIF

         IF ::osql:lPostgresql8
            cSqlA += " A." + SR_DBQUALIFYM(cCol) + " NULLS FIRST,"
            cSqlD += " A." + SR_DBQUALIFYM(cCol) + " DESC NULLS LAST,"
         ELSE
            cSqlA += " A." + SR_DBQUALIFYM(cCol) + ","
            cSqlD += " A." + SR_DBQUALIFYM(cCol) + " DESC,"
         ENDIF

         IF (nPos := AScan(::aNames, {|x|x == cCol})) != 0
            IF ::aNames[nPos] != ::cRecnoName
               ::aIndex[nInd, SR_AINDEX_SYNTH_INDEX_COL_POS] := nPos
               Switch ::aFields[nPos, SR_FIELD_TYPE]
               Case "C"
                  IF ::aNames[nPos] == ::cDeletedName
                     cXBase += "Deleted() + "
                  ELSE
                     cXBase += ::aNames[nPos] + " + "
                  ENDIF
                  Exit
               Case "D"
                  cXBase += "DTOS(" + ::aNames[nPos] + ") + "
                  Exit
               Case "T"
                  cXBase += "TTOS(" + ::aNames[nPos] + ") + " // TODO: TTOS -> HB_TTOS
                  Exit
               Case "N"
                  cXBase += "STR(" + ::aNames[nPos] + ", " + AllTrim(Str(::aFields[nPos, SR_FIELD_LEN])) + ", " + AllTrim(Str(::aFields[nPos, SR_FIELD_DEC])) + ") + "
                  Exit
               Case "L"
                  cXBase += "Sr_cdbvalue("+ ::aNames[nPos] + ")" + " + "
               EndSwitch
            ENDIF
         ELSE
            ::RunTimeErr("18", SR_Msg(18) + cCol + " Table : " + ::cFileName)
            Return 0       // error exit
         ENDIF

         ::aIndex[nInd, SR_AINDEX_INDEX_FIELDS, i] := {aCols[i], nPos}

      Next i

      cXBase := Left(cXBase, Len(cXBase) - 2)
      cSqlA := Left(cSqlA, Len(cSqlA) - 1) + " "
      cSqlD := Left(cSqlD, Len(cSqlD) - 1) + " "

      ::aIndex[nInd, SR_AINDEX_ORDER_ASCEND] := cSqlA
      ::aIndex[nInd, SR_AINDEX_ORDER_DESEND] := cSqlD
      ::aIndex[nInd, SR_AINDEX_INDEX_KEY] := RTrim(IIf(nInd > 0 .AND. (!Empty(::aIndexMgmnt[nInd, SR_INDEXMAN_COLUMNS])), ::aIndexMgmnt[nInd, SR_INDEXMAN_IDXKEY], cXBase))
      IF !Empty(::aIndexMgmnt[nInd, SR_INDEXMAN_COLUMNS])
         IF RDDNAME() == "SQLEX"
            // SQLEX does not expose the INDKEY_ column as a field, so the key
            // codeblock must evaluate the original xBase expression client
            // side (same value stored in INDKEY_, without the recno suffix)
            ::aIndex[nInd, SR_AINDEX_INDEX_KEY_CODEBLOCK] := &("{|| SR_Val2Char(" + AllTrim(::aIndexMgmnt[nInd, SR_INDEXMAN_IDXKEY]) + ") }")
         ELSE
            ::aIndex[nInd, SR_AINDEX_INDEX_KEY_CODEBLOCK] := AScan(::aNames, "INDKEY_" + AllTrim(::aIndexMgmnt[nInd, SR_INDEXMAN_COLUMNS]))
         ENDIF
      ELSE
         ::aIndex[nInd, SR_AINDEX_INDEX_KEY_CODEBLOCK] := &("{|| " + cXBase + " }")
      ENDIF
      IF SubStr(::aIndexMgmnt[nInd, SR_INDEXMAN_FOR_EXPRESS], 1, 1) != "#"
         ::aIndex[nInd, SR_AINDEX_FOR_CLAUSE] := RTrim(::aIndexMgmnt[nInd, SR_INDEXMAN_FOR_EXPRESS])
      ELSE
         ::aIndex[nInd, SR_AINDEX_FOR_CLAUSE] := "INDFOR_" + SubStr(::aIndexMgmnt[nInd, SR_INDEXMAN_FOR_EXPRESS], 2, 3) + " = 'T'"
      ENDIF
      ::aIndex[nInd, SR_AINDEX_STR_DESCENDS] := ""
      ::aIndex[nInd, SR_AINDEX_SYNTH_INDEX_COL_POS] := IIf(nInd > 0 .AND. (!Empty(::aIndexMgmnt[nInd, SR_INDEXMAN_COLUMNS])), ::aIndex[nInd, SR_AINDEX_SYNTH_INDEX_COL_POS], 0)

      IF lSyntheticVirtual
         ::aIndex[nInd, SR_AINDEX_VIRTUAL_INDEX_EXPR] := ::GetSyntheticVirtualExpr(aCols, "A")
      ENDIF

   Next nInd

   ::lStable := .F.

   IF Len(::aIndexMgmnt) > 0
      Return ::sqlOrderListFocus(1)
   ENDIF

Return 0

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:OrderBy(nOrder, lAscend, lRec)

   DEFAULT nOrder TO ::aInfo[SR_AINFO_INDEXORD]
   DEFAULT lRec TO .T.

   lAscend := IIf(::aInfo[SR_AINFO_REVERSE_INDEX], !lAscend, lAscend)

   IF lRec
      IF nOrder == 0 .OR. nOrder > Len(::aIndex)
         Return " ORDER BY A." + SR_DBQUALIFYM(::cRecnoName) + IIf(lAscend, " ", " DESC ")
      ENDIF
      Return ::aIndex[nOrder, IIf(lAscend, SR_AINDEX_ORDER_ASCEND, SR_AINDEX_ORDER_DESEND)]
   ELSE
      IF nOrder == 0 .OR. nOrder > Len(::aIndex)
         Return " "
      ENDIF
      Return StrTran(::aIndex[nOrder, IIf(lAscend, SR_AINDEX_ORDER_ASCEND, SR_AINDEX_ORDER_DESEND)], ", A." + SR_DBQUALIFYM(::cRecnoName), "")
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:FirstFetch(nDirection)

   Local uRecord
   Local nFecth
   Local nBlockPos := 0
   Local nPos
   Local nOldBg
   Local nOldEnd
   Local lCacheIsEmpty

   HB_SYMBOL_UNUSED(nBlockPos)

   DEFAULT nDirection TO SR_ORD_INVALID

   ::oSql:nRetCode := ::oSql:Fetch(, .F., ::aFields)

   IF ::lFetchAll
      nDirection := SR_ORD_DIR_FWD
      ::nCurrentFetch := Max(::nCurrentFetch, 50)
   ENDIF

   Switch ::oSql:nRetCode

   Case SQL_SUCCESS
      ::lNoData := .F.
      ::aInfo[SR_AINFO_EOF] := .F.
      ::aInfo[SR_AINFO_BOF] := .F.
      ::lEmptyTable := .F.
      nOldBg := ::aInfo[SR_AINFO_NCACHEBEGIN]
      nOldEnd := ::aInfo[SR_AINFO_NCACHEEND]
      lCacheIsEmpty := (nOldBg == nOldEnd) .AND. nOldEnd == 0

      IF nDirection == SR_ORD_DIR_FWD
         IF (::aInfo[SR_AINFO_NPOSCACHE] + 1) > (SR_CACHE_PAGE_SIZE * 3)
            nBlockPos := 1
         ELSE
            nBlockPos := ::aInfo[SR_AINFO_NPOSCACHE] + 1
         ENDIF
         ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NPOSCACHE] + ::nCurrentFetch
         IF nOldBg == nOldEnd
            IF ::aInfo[SR_AINFO_NCACHEEND] > SR_CACHE_PAGE_SIZE * 3   // 3 pages...
               ::aInfo[SR_AINFO_NCACHEEND] -= (SR_CACHE_PAGE_SIZE * 3)
            ENDIF
            ::aInfo[SR_AINFO_EOF_AT] := 0
         ELSEIF nOldBg < nOldEnd
            IF ::aInfo[SR_AINFO_NCACHEEND] > SR_CACHE_PAGE_SIZE * 3   // 3 pages...
               ::aInfo[SR_AINFO_NCACHEEND] -= (SR_CACHE_PAGE_SIZE * 3)
               IF ::aInfo[SR_AINFO_NCACHEEND] >= (::aInfo[SR_AINFO_NCACHEBEGIN] - 2)
                  ::aInfo[SR_AINFO_NCACHEBEGIN] := ::aInfo[SR_AINFO_NCACHEEND] + 2
               ENDIF
               ::aInfo[SR_AINFO_EOF_AT] := 0
               ::aInfo[SR_AINFO_BOF_AT] := 0
            ENDIF
         ELSE
            IF ::aInfo[SR_AINFO_NCACHEEND] >= (::aInfo[SR_AINFO_NCACHEBEGIN] - 2)
               ::aInfo[SR_AINFO_NCACHEBEGIN] := ::aInfo[SR_AINFO_NCACHEEND] + 2
               ::aInfo[SR_AINFO_EOF_AT] := 0
               ::aInfo[SR_AINFO_BOF_AT] := 0
            ENDIF
            IF ::aInfo[SR_AINFO_NCACHEEND] > SR_CACHE_PAGE_SIZE * 3   // 3 pages...
               ::aInfo[SR_AINFO_NCACHEEND] -= (SR_CACHE_PAGE_SIZE * 3)
               ::aInfo[SR_AINFO_EOF_AT] := 0
               ::aInfo[SR_AINFO_BOF_AT] := 0
            ENDIF
            IF ::aInfo[SR_AINFO_NCACHEBEGIN] > SR_CACHE_PAGE_SIZE * 3   // 3 pages...
               ::aInfo[SR_AINFO_NCACHEBEGIN] -= (SR_CACHE_PAGE_SIZE * 3)
               ::aInfo[SR_AINFO_EOF_AT] := 0
               ::aInfo[SR_AINFO_BOF_AT] := 0
            ENDIF

         ENDIF
         IF ::aInfo[SR_AINFO_NCACHEBEGIN] == 0
            ::aInfo[SR_AINFO_NCACHEBEGIN] := 1
         ENDIF
         IF ::aInfo[SR_AINFO_NPOSCACHE] == 0
            ::aInfo[SR_AINFO_NPOSCACHE] := 1
         ENDIF
         IF ::aCache[nBlockPos] == NIL
            ::aCache[nBlockPos] := Array(Len(::aLocalBuffer))
         ENDIF
         ::oSql:GetLine(::aFields, .F., @::aCache[nBlockPos])
         uRecord := ::aCache[nBlockPos, ::hnRecno]
         IF ::aInfo[SR_AINFO_NPOSCACHE] == 0
            ::aInfo[SR_AINFO_NPOSCACHE] := 1
         ENDIF
         nPos := ::aInfo[SR_AINFO_NPOSCACHE] + IIf(lCacheIsEmpty, 0, 1)
         IF nPos > (SR_CACHE_PAGE_SIZE * 3)
            nPos := 1
         ENDIF

         IF ::lFetchAll
            AAdd(::aFetch, uRecord)
         ENDIF

      ELSEIF nDirection == SR_ORD_DIR_BWD

         IF (::aInfo[SR_AINFO_NPOSCACHE] - 1) < 1
            nBlockPos := SR_CACHE_PAGE_SIZE * 3
         ELSE
            nBlockPos := ::aInfo[SR_AINFO_NPOSCACHE] - 1
         ENDIF
         ::aInfo[SR_AINFO_NCACHEBEGIN] := ::aInfo[SR_AINFO_NPOSCACHE] - ::nCurrentFetch
         IF nOldBg == nOldEnd
            IF ::aInfo[SR_AINFO_NCACHEBEGIN] < 1
               ::aInfo[SR_AINFO_NCACHEBEGIN] += (SR_CACHE_PAGE_SIZE * 3)
            ENDIF
            ::aInfo[SR_AINFO_EOF_AT] := 0

         ELSEIF nOldBg < nOldEnd
            IF ::aInfo[SR_AINFO_NCACHEBEGIN] < 1
               ::aInfo[SR_AINFO_NCACHEBEGIN] += (SR_CACHE_PAGE_SIZE * 3)
               IF (::aInfo[SR_AINFO_NCACHEEND] + 2) >= ::aInfo[SR_AINFO_NCACHEBEGIN]
                  ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NCACHEBEGIN] - 2
               ENDIF
               ::aInfo[SR_AINFO_EOF_AT] := 0
               ::aInfo[SR_AINFO_BOF_AT] := 0
            ENDIF
         ELSE
            IF (::aInfo[SR_AINFO_NCACHEEND] + 2) >= ::aInfo[SR_AINFO_NCACHEBEGIN]
               ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NCACHEBEGIN] - 2
               ::aInfo[SR_AINFO_EOF_AT] := 0
               ::aInfo[SR_AINFO_BOF_AT] := 0
            ENDIF
            IF ::aInfo[SR_AINFO_NCACHEBEGIN] < 1
               ::aInfo[SR_AINFO_NCACHEBEGIN] += (SR_CACHE_PAGE_SIZE * 3)
               ::aInfo[SR_AINFO_EOF_AT] := 0
               ::aInfo[SR_AINFO_BOF_AT] := 0
            ENDIF
            IF ::aInfo[SR_AINFO_NCACHEEND] < 1
               ::aInfo[SR_AINFO_NCACHEEND] += (SR_CACHE_PAGE_SIZE * 3)
               ::aInfo[SR_AINFO_EOF_AT] := 0
               ::aInfo[SR_AINFO_BOF_AT] := 0
            ENDIF
         ENDIF

         IF ::aInfo[SR_AINFO_NCACHEEND] == 0
            ::aInfo[SR_AINFO_NCACHEEND] := (SR_CACHE_PAGE_SIZE * 3)
         ENDIF
         IF ::aInfo[SR_AINFO_NPOSCACHE] == 0
            ::aInfo[SR_AINFO_NPOSCACHE] := (SR_CACHE_PAGE_SIZE * 3)
         ENDIF
         IF ::aCache[nBlockPos] == NIL
            ::aCache[nBlockPos] := Array(Len(::aLocalBuffer))
         ENDIF
         ::oSql:GetLine(::aFields, .F., @::aCache[nBlockPos])
         uRecord := ::aCache[nBlockPos, ::hnRecno]
         nPos := ::aInfo[SR_AINFO_NPOSCACHE] - IIf(lCacheIsEmpty, 0, 1)
         IF nPos < 1
            nPos := (SR_CACHE_PAGE_SIZE * 3)
         ENDIF

      ELSE
         ::aInfo[SR_AINFO_NPOSCACHE] := ::aInfo[SR_AINFO_NCACHEBEGIN] := ::aInfo[SR_AINFO_NCACHEEND] := nBlockPos := 1
         ::oSql:GetLine(::aFields, .F., @::aCache[1])
         uRecord := ::aCache[nBlockPos, ::hnRecno]
      ENDIF

      IF nDirection == SR_ORD_DIR_FWD .OR. nDirection == SR_ORD_DIR_BWD
         For nFecth := 1 to ::nCurrentFetch // TODO: nFecth -> nFetch
            ::oSql:nRetCode := ::oSql:Fetch(NIL, .F., ::aFields)
            IF ::oSql:nRetCode != SQL_SUCCESS
               IF ::oSql:nRetCode == SQL_ERROR
                  DEFAULT ::cLastComm TO ::oSql:cLastComm
                  ::RunTimeErr("999", "[FetchLine Failure][" + AllTrim(Str(::oSql:nRetCode)) + "] " + ::oSql:LastError() + SR_CRLF + SR_CRLF + ;
                     "Last command sent to database : " + SR_CRLF + ::cLastComm)
               ENDIF
               IF nDirection == SR_ORD_DIR_FWD
                  ::aInfo[SR_AINFO_EOF_AT] := uRecord
                  ::aInfo[SR_AINFO_NCACHEEND] := nPos
               ELSE
                  ::aInfo[SR_AINFO_BOF_AT] := uRecord
                  ::aInfo[SR_AINFO_NCACHEBEGIN] := nPos
               ENDIF

               Exit
            ENDIF
            IF nDirection == SR_ORD_DIR_FWD
               nPos ++
               IF nPos > (SR_CACHE_PAGE_SIZE * 3)
                  nPos -= (SR_CACHE_PAGE_SIZE * 3)
               ENDIF
            ELSE
               nPos--
               IF nPos < 1
                  nPos += (SR_CACHE_PAGE_SIZE * 3)
               ENDIF
            ENDIF

            ::oSql:GetLine(::aFields, .F., @::aCache[nPos])
            uRecord := ::aCache[nPos, ::hnRecno]
            IF ::lFetchAll
               AAdd(::aFetch, uRecord)
            ENDIF
         Next nFecth
      ENDIF
      IF ::aCache[::aInfo[SR_AINFO_NPOSCACHE]] != NIL
         ::GetBuffer()     // Loads current cache position to record buffer
      ENDIF
      Exit

   Case SQL_NO_DATA_FOUND
      ::lNoData := .T.
      IF nDirection == SR_ORD_DIR_BWD
         ::aInfo[SR_AINFO_BOF] := .T.
         ::aInfo[SR_AINFO_BOF_AT] := ::aInfo[SR_AINFO_RECNO]
      ELSEIF nDirection == SR_ORD_DIR_FWD
         ::aInfo[SR_AINFO_EOF_AT] := ::aInfo[SR_AINFO_RECNO]
         ::GetBuffer(.T.)         // Clean Buffer
      ELSE
         ::GetBuffer(.T.)         // Clean Buffer
      ENDIF
      Exit

   SR_OTHERWISE
      ::lNoData := .T.
      DEFAULT ::cLastComm TO ::oSql:cLastComm
      ::RunTimeErr("999", "[Fetch Failure/First][" + AllTrim(Str(::oSql:nRetCode)) + "] " + ::oSql:LastError() + SR_CRLF + SR_CRLF + ;
         "Last command sent to database : " + SR_CRLF + ::cLastComm)

   EndSwitch

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:Stabilize()

   Local nLen
   Local nPos
   Local nRec
   Local aPos
   Local i
   Local aXF
   Local aFld
   Local lXF
   Local nLast := 0

   HB_SYMBOL_UNUSED(nLast)

   IF ::lStable .OR. ::aInfo[SR_AINFO_INDEXORD] == 0 .OR. Len(::aIndex) == 0 .AND. Len(::aCache) > 0
      Return NIL
   ENDIF

   // Stabilize means re-order the workarea cache

   nLen := Len(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS]) // - 1      // This "-1" is to removes the NRECNO column
   nRec := ::aLocalBuffer[::hnRecno]

   aXF := Array(nLen)
   lXF := .F.
   For i := 1 To nLen
      aFld := ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i]
      IF Len(aFld) >= SR_IDXFLD_XFORM .AND. aFld[SR_IDXFLD_XFORM] != NIL
         aXF[i] := aFld[SR_IDXFLD_XFORM]
         lXF := .T.
      ENDIF
   Next i

   IF lXF              // Expression index: sort cache in the transformed domain
      aPos := Array(nLen)
      For i := 1 To nLen
         aPos[i] := ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i, 2]
      Next i
      ASort(::aCache, , , {|x, y|aOrdX(x, y, aPos, aXF)})
   ELSEIF nLen == 1      // One field index is easy and fast !
      nPos := ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, 1, 2]
      ASort(::aCache, , , {|x, y|x[nPos] < y[nPos]})
   ELSE
      aPos := Array(nLen)
      For i := 1 To nLen
         aPos[i] := ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i, 2]
      Next i
      ASort(::aCache, , , {|x, y|aOrd(x, y, aPos)})
   ENDIF

   ::aInfo[SR_AINFO_NPOSCACHE] := AScan(::aCache, {|x|x[::hnRecno] == nRec})

   IF ::aInfo[SR_AINFO_NPOSCACHE] == 0
      ::aInfo[SR_AINFO_NPOSCACHE] := Len(::aCache)
   ENDIF

   ::GetBuffer(.F., ::aInfo[SR_AINFO_NPOSCACHE])
   ::lStable := .T.
   ::aInfo[SR_AINFO_FOUND] := .F.

   ::aInfo[SR_AINFO_BOF] := Len(::aCache) == 0
   ::aInfo[SR_AINFO_EOF] := Len(::aCache) == 0

   ::lNoData := .F.

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:Normalize(nDirection)

   Local nRet := 1

   // Returns : 0 - Nothing, 1 Ok, 2 GoOut()

   DEFAULT nDirection TO 1

   // Can the actual record pass the filters ?_

   Do While !(Eval(::bScope, ::aLocalBuffer) .AND. Eval(::bFilter, ::aLocalBuffer))
      nRet := ::SkipRawCache(nDirection)
      IF nRet != 1
         // EOF or BOF
         Exit
      ENDIF
   EndDo

   Do Case
   Case nDirection < 0 .AND. nRet == 0      // BOF
      nDirection := 1
      Do While !(Eval(::bScope, ::aLocalBuffer) .AND. Eval(::bFilter, ::aLocalBuffer))
         nRet := ::SkipRawCache(nDirection)
         IF nRet != 1
            ::GetBuffer(.T.)
            Exit
         ENDIF
      EndDo
      ::aInfo[SR_AINFO_BOF] := .T.
   EndCase

Return nRet

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:SkipRawCache(nToSkip)

   Local nRet := 0

   HB_SYMBOL_UNUSED(nRet)

   DEFAULT nToSkip TO 1

   Do Case
   Case ::aInfo[SR_AINFO_NPOSCACHE] + nToSkip > 0 .AND. ::aInfo[SR_AINFO_NPOSCACHE] + nToSkip <= Len(::aCache) .AND. nToSkip != 0
      ::GetBuffer(.F., ::aInfo[SR_AINFO_NPOSCACHE] + nToSkip)
      Return 1
   Case ::aInfo[SR_AINFO_NPOSCACHE] + nToSkip < 1
      ::GetBuffer(.F., 1)
      Return 0
   Case ::aInfo[SR_AINFO_NPOSCACHE] + nToSkip > Len(::aCache)
      ::aInfo[SR_AINFO_BOF] := .F.
      ::GetBuffer(.T.)
   EndCase

Return 0

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:CheckCache(oWorkArea)

   Local nRecno := ::aLocalBuffer[::hnRecno]

   HB_SYMBOL_UNUSED(nRecno)

   IF oWorkArea:aInfo[SR_AINFO_EOF]
      oWorkArea:aInfo[SR_AINFO_NCACHEEND] := oWorkArea:aInfo[SR_AINFO_NCACHEBEGIN] := 0
      oWorkArea:aInfo[SR_AINFO_NPOSCACHE] := 0
   ELSE
      IF oWorkArea:aLocalBuffer[::hnRecno] == ::aLocalBuffer[::hnRecno]
         ACopy(::aLocalBuffer, oWorkArea:aLocalBuffer)
      ENDIF
      oWorkArea:aInfo[SR_AINFO_NCACHEEND] := oWorkArea:aInfo[SR_AINFO_NCACHEBEGIN] := 0
      oWorkArea:aInfo[SR_AINFO_NPOSCACHE] := 0
   ENDIF
   oWorkArea:aInfo[SR_AINFO_EOF_AT] := 0
   oWorkArea:aInfo[SR_AINFO_BOF_AT] := 0

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:WhereEqual()

Return " WHERE " + SR_DBQUALIFYM(::cRecnoName) + " = " + ::Quoted(::aInfo[SR_AINFO_RECNO])

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:Quoted(uData, trim, nLen, nDec, nTargetDB, lSynthetic)

   Local cType := ValType(uData)
   Local cRet

   DEFAULT trim TO .F.
   DEFAULT nTargetDB TO ::oSql:cTargetDB
   DEFAULT lSynthetic TO .F.

   IF cType $ "CM" .AND. nLen != NIL
      uData := Left(uData, nLen)
   ENDIF

   IF ::nTCCompat > 0
      trim := .F.
   ENDIF

   IF Empty(uData) .AND. cType == "D"
      IF lSynthetic
         Return "        "
      ELSE
         // uData := SToD("17550101") // Lowest date allowed by MSSQL Server
         Return "NULL"
      ENDIF
   ENDIF

   Switch cType

   Case "C"
   Case "M"
      IF !trim
         Return "E'" + RTrim(SR_ESCAPESTRING(uData, ::oSql:nSystemID)) + "'"
      ELSEIF trim
         Return "E'" + RTrim(SR_ESCAPESTRING(uData, ::oSql:nSystemID)) + "'"
      ENDIF
      Exit

   Case "D"
      Return "'" + DToS(uData) + "'"

   Case "T"
      IF nLen == 4
         Return "'" + HB_TSTOSTR(udata, .T.) + "'"
      ENDIF
      //Return "'" + Transform(hb_ttos(uData), '@R 9999-99-99 99:99:99') + "'"
      Return "'" + HB_TSTOSTR(uData) + "'"

   Case "N"
      IF nLen == NIL
         Return LTrim(Str(uData))
      ELSEIF nLen != NIL
         Return LTrim(Str(uData, nLen, nDec))
      ENDIF

   Case "L"
      Return IIf(uData, "true", "false")

   SR_OTHERWISE

      IF HB_IsArray(uData) .AND. SR_SetSerializeArrayAsJson()
         cRet := hb_jsonencode(uData,.F.)
         Return ::Quoted(cRet, trim, nLen, nDec, nTargetDB)
      ENDIF
      cRet := SR_STRTOHEX(HB_Serialize(uData))
      Return ::Quoted(SR_SQL_SERIALIZED_SIGNATURE + Str(Len(cRet), 10) + cRet, trim, nLen, nDec, nTargetDB)

   EndSwitch

Return ""

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:QuotedNull(uData, trim, nLen, nDec, nTargetDB, lNull, lMemo)

   Local cType := ValType(uData)
   Local cRet
   Local cOldSet := SET(_SET_DATEFORMAT)

   HB_SYMBOL_UNUSED(cOldSet)

   DEFAULT trim TO .F.
   DEFAULT nTargetDB TO ::oSql:nSystemID
   DEFAULT lNull TO .T.
   DEFAULT lMemo TO .F.

   IF Empty(uData) .AND. (!cType $ "AOH") .AND. (cType $ "DCMNT" .AND. cType != "L")
      IF lNull
         Return "NULL"
      ELSE
         Switch cType
         Case "D"
         Case "T"
            Return "NULL"
         Case "C"
         Case "M"
            IF ::nTCCompat > 0
               Return "'" + uData + "'"
            ENDIF
            IF SR_SETPGSOLDBEHAVIOR()
               Return "''"
            ELSE
               Return "' '"
            ENDIF
            Return "' '"
         Case "N"
            Return "0"
         EndSwitch
      ENDIF
   ENDIF

   IF cType $ "CM" .AND. nLen != NIL
      IF ::nTCCompat > 0
         trim := .F.
         uData := PadR(uData, nLen)
      ELSE
         uData := Left(uData, nLen)
      ENDIF
   ENDIF

   Switch cType

   Case "C"
   Case "M"
      IF !trim
         Return "E'" + SR_ESCAPESTRING(uData, nTargetDB) + "'"
      ELSEIF trim
         Return "E'" + RTrim(SR_ESCAPESTRING(uData, nTargetDB)) + "'"
      ENDIF

   Case "D"
      IF !lMemo
         Return "'" + DToS(uData) + "'"
      ENDIF
      cRet := SR_STRTOHEX(HB_Serialize(uData))
      Return ::Quoted(SR_SQL_SERIALIZED_SIGNATURE + Str(Len(cRet), 10) + cRet, .F., , , nTargetDB)

   Case "T"
      IF Empty(uData)
         Return "NULL"
      ENDIF
      IF nLen == 4
         Return "'" + HB_TSTOSTR(udata, .T.) + "'"
      ENDIF
      //Return "'" + Transform(hb_ttos(uData), '@R 9999-99-99 99:99:99') + "'"
      Return "'" + HB_TSTOSTR(uData) + "'"

   Case "N"
      IF nLen != NIL .AND. !lMemo
         Return LTrim(Str(uData, nLen + 1, nDec))
      ELSEIF !lMemo
         Return LTrim(Str(uData))
      ENDIF
      cRet := SR_STRTOHEX(HB_Serialize(uData))
      Return ::Quoted(SR_SQL_SERIALIZED_SIGNATURE + Str(Len(cRet), 10) + cRet, .F., , , nTargetDB)

   Case "L"
      IF !lMemo
         Return IIf(uData, "true", "false")
      ENDIF
      cRet := SR_STRTOHEX(HB_Serialize(uData))
      Return ::Quoted(SR_SQL_SERIALIZED_SIGNATURE + Str(Len(cRet), 10) + cRet, .F., , , nTargetDB)

   SR_OTHERWISE
      IF HB_IsArray(uData) .AND. SR_SetSerializeArrayAsJson()
         cRet := hb_jsonencode(uData, .F.)
         Return ::Quoted(cRet, .F., , , nTargetDB)
      ENDIF
      cRet := SR_STRTOHEX(HB_Serialize(uData))
      Return ::Quoted(SR_SQL_SERIALIZED_SIGNATURE + Str(Len(cRet), 10) + cRet, .F., , , nTargetDB)

   EndSwitch

Return ""

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:HistExpression(n, cAlias)

   // parameter n +- 0 -> (default) active record at current date
   //             |- 1 -> record last version
   //             +- 2 -> record first version

   Local cRet := ""
   Local cAl1
   Local cAl2

   IF !::lHistoric .OR. !::lHistEnable
      Return ""
   ENDIF

   IF ::nCnt == NIL
      ::nCnt := 1
   ENDIF

   cAl1 := "W" + StrZero(++::nCnt, 3)
   cAl2 := "W" + StrZero(++::nCnt, 3)
   HB_SYMBOL_UNUSED(cAl2)

   IF ::nCnt >= 997
      ::nCnt := 1
   ENDIF

   DEFAULT cAlias TO "A"

   IF SR_GetlUseDTHISTAuto()
      DEFAULT ::CurrDate TO SR_GetActiveDt()
   ELSE
      ::CurrDate := SR_GetActiveDt()
   ENDIF

   DEFAULT n TO 0

   cRet += "(" + cAlias + ".DT__HIST = (SELECT" + IIf(n == 3, " MIN(", " MAX(") + cAl1 + ".DT__HIST) FROM "
   cRet += ::cQualifiedTableName + " " + cAl1 + " WHERE " + cAlias + "." + ::cColPK + "="
   cRet += cAl1 + "." + ::cColPK

   IF n == 0
      cRet += " AND " + cAl1 + ".DT__HIST <= " + SR_cDBValue(::CurrDate)
   ENDIF

   cRet += "))"

Return cRet

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:WriteBuffer(lInsert, aBuffer)

   Local cRet := ""
   Local cVal := ""
   Local lFirst := .T.
   Local cWh
   Local aRet
   Local nLen
   Local nDec
   Local lNull
   Local lMemo
   Local i
   Local nInd
   Local cKey
   Local nRet
   Local nThisField
   Local cIdent := ""
   Local lML
   Local lMustUPD := .F.
   Local aMemos := {}
   Local cMemo
   Local oXml

   DEFAULT lInsert TO ::aInfo[SR_AINFO_ISINSERT]
   DEFAULT aBuffer TO ::aLocalBuffer

   ASize(::aLocalBuffer, ::nFields)

   IF !lInsert .AND. ::aInfo[SR_AINFO_EOF] .AND. ::aInfo[SR_AINFO_BOF]
      ::RunTimeErr("1")
      Return .F.
   ENDIF

   IF !lInsert .AND. Empty(aBuffer[::hnRecno])
      Return .F.
   ENDIF

   ::aInfo[SR_AINFO_ISINSERT] := .F.
   ::aInfo[SR_AINFO_HOT] := .F.
   ::aInfo[SR_AINFO_EOF_AT] := 0
   ::aInfo[SR_AINFO_BOF_AT] := 0

   IF ::lHistoric .AND. (!Empty(aBuffer[::nPosDtHist])) .AND. (!Empty(aBuffer[::hnRecno]))
      aRet := {}

      IF SR_GetlUseDTHISTAuto()
         ::oSql:Exec("SELECT " + SR_DBQUALIFYM(::cRecnoName) + " FROM " + ::cQualifiedTableName + " WHERE " + ;
            ::cColPK + " = " + SR_cDbValue(aBuffer[::nPosColPK]) + " AND DT__HIST = " + SR_cDbValue(aBuffer[::nPosDtHist]), ;
            .F., .T., @aRet)
      ELSE
         ::oSql:Exec("SELECT " + SR_DBQUALIFYM(::cRecnoName) + " FROM " + ::cQualifiedTableName + " WHERE " + ;
            ::cColPK + " = " + SR_cDbValue(aBuffer[::nPosColPK]) + " AND DT__HIST = " + SR_cDbValue(SR_GetActiveDt()), ;
            .F., .T., @aRet)
      ENDIF

      IF Len(aRet) > 0
         lInsert := .F.
         lMustUPD := .T.
      ENDIF
   ENDIF

   IF ::lHistoric .AND. !lMustUPD

      IF Empty(aBuffer[::nPosDtHist])
         aBuffer[::nPosDtHist] := SR_GetActiveDt()
      ENDIF
      IF !lInsert
         IF ::lVers
            lInsert := .T.
            IF (!::oSql:lUseSequences .OR. !::lUseSequences)
               ::aInfo[SR_AINFO_RECNO] := 0
               aBuffer[::hnRecno] := 0               // This forces NEW recno number
            ENDIF
            IF ::dNextDt == NIL
               aBuffer[::nPosDtHist] := SR_GetActiveDt()
            ELSE
               aBuffer[::nPosDtHist] := ::dNextDt
            ENDIF
         ENDIF
      ENDIF
   ENDIF

   Do Case
   Case !lInsert
      IF ::lCanUpd
         For nThisField := 1 To ::nFields
            IF      SubStr(::aNames[nThisField], 1, 7) == "INDKEY_" ;
               .OR. SubStr(::aNames[nThisField], 1, 7) == "INDFOR_" ;
               .OR. aBuffer[nThisField] == NIL
               Loop
            ENDIF

            nLen := ::aFields[nThisField, SR_FIELD_LEN]
            nDec := ::aFields[nThisField, SR_FIELD_DEC]
            lNull := ::aFields[nThisField, SR_FIELD_NULLABLE]
            lMemo := ::aFields[nThisField, SR_FIELD_TYPE] == "M"
            lML := ::aFields[nThisField, SR_FIELD_MULTILANG]
            IF lMemo .AND. ::aFields[nThisField, SR_FIELD_DOMAIN] == SQL_LONGVARCHARXML
               lMemo := .F.
            ENDIF
            IF lML .OR. ;
               (::aOldBuffer[nThisField] == NIL) .OR.;
               (lMemo .AND. (!HB_IsChar(::aOldBuffer[nThisField]) .OR. !HB_IsChar(aBuffer[nThisField]))) .OR.;
               ((!::aOldBuffer[nThisField] == aBuffer[nThisField]) .AND. (nThisField != ::hnRecno))

               IF lML .AND. HB_IsString(aBuffer[nThisField])
                  aBuffer[nThisField] := hb_Hash(SR_SetBaseLang(), aBuffer[nThisField])
               ENDIF
               // TODO: review
               IF (lMemo .OR. lML) .AND. ::oSql:nSystemID == SQLRDD_RDBMS_IBMDB2 .AND. ::aFields[nThisField, SR_FIELD_DOMAIN] != SQL_FAKE_LOB
#ifdef SQLRDD_TOPCONN
               ELSEIF ::aFields[nThisField, SR_FIELD_DOMAIN] == SQL_FAKE_DATE
                  cRet += IIf(!lFirst, ", ", "") + SR_DBQUALIFYM(::aNames[nThisField]) + " = '" + DToS(aBuffer[nThisField]) + "' "
               ELSEIF ::aFields[nThisField, SR_FIELD_DOMAIN] == SQL_FAKE_NUM
                  cRet += IIf(!lFirst, ", ", "") + SR_DBQUALIFYM(::aNames[nThisField]) + " = " + Str(aBuffer[nThisField], nLen, nDec) + " "
#endif
               ELSEIF ::aFields[nThisField, SR_FIELD_DOMAIN] != SQL_GUID
                  cRet += IIf(!lFirst, ", ", "") + SR_DBQUALIFYM(::aNames[nThisField]) + " = " + ::QuotedNull(aBuffer[nThisField], .T., IIf(lMemo, NIL, nLen), nDec, , lNull, lMemo) + " "
               ELSEIF ::aFields[nThisField, SR_FIELD_DOMAIN] == SQL_LONGVARCHARXML
                  oXml := sr_arraytoXml(aBuffer[nThisField])
#ifdef __XHARBOUR__
                  nlen := Len(oxml:tostring(HBXML_STYLE_NONEWLINE))
                  cVal := IIf(!lFirst, ", ", "") + SR_DBQUALIFYM(::aNames[nThisField]) + " = " + ::QuotedNull(oxml:tostring(HBXML_STYLE_NONEWLINE), .T., IIf(lMemo, NIL, nLen), nDec, , lNull, lMemo)
#else
                  nlen := Len(oxml:tostring(SR_XML_STYLE_NONEWLINE))
                  cVal := IIf(!lFirst, ", ", "") + SR_DBQUALIFYM(::aNames[nThisField]) + " = " + ::QuotedNull(oxml:tostring(SR_XML_STYLE_NONEWLINE), .T., IIf(lMemo, NIL, nLen), nDec, , lNull, lMemo)
#endif
               ELSE
                  Loop
               ENDIF
               lFirst := .F.
               ::aOldBuffer[nThisField] := aBuffer[nThisField]
            ENDIF
         Next nThisField

         IF !lFirst            // Smth has been updated

            // Write the index columns

            IF !lFirst
               For nInd := 1 To Len(::aIndexMgmnt)
                  IF !Empty(::aIndexMgmnt[nInd, SR_INDEXMAN_COLUMNS])
                     cKey := (::cAlias)->(SR_ESCAPESTRING(Eval(::aIndexMgmnt[nInd, SR_INDEXMAN_KEY_CODEBLOCK]), ::oSql:nSystemID))
                     cRet += ", " + SR_DBQUALIFYM("INDKEY_" + AllTrim(::aIndexMgmnt[nInd, SR_INDEXMAN_COLUMNS])) + " = E'" + cKey + "' "
                     ::aLocalBuffer[::aIndexMgmnt[nInd, SR_INDEXMAN_SYNTH_COLPOS]] := cKey
                  ENDIF
                  IF !Empty(::aIndexMgmnt[nInd, SR_INDEXMAN_FOR_CODEBLOCK])
                     cKey := (::cAlias)->(Eval(::aIndexMgmnt[nInd, SR_INDEXMAN_FOR_CODEBLOCK]))
                     cRet += ", " + SR_DBQUALIFYM("INDFOR_" + SubStr(::aIndexMgmnt[nInd, SR_INDEXMAN_FOR_EXPRESS], 2, 3)) + " = E'" + cKey + "' "
                     ::aLocalBuffer[::aIndexMgmnt[nInd, SR_INDEXMAN_FOR_COLPOS]] := cKey
                  ENDIF
               Next nInd
            ENDIF

            cWh := ::WhereEqual()

            IF Empty(cWh)
               ::dNextDt := NIL
               ::RuntimeErr("4")
               Return .F.
            ENDIF

            IF ::oSql:Execute(::cUpd + cRet + cWh, , ::nLogMode) != SQL_SUCCESS
               ::RuntimeErr("16", SR_Msg(16) + ::oSql:LastError() + SR_CRLF + SR_CRLF + ;
                  SR_Msg(14) + SR_CRLF + ::oSql:cLastComm)
               ::dNextDt := NIL
               Return .F.
            ENDIF

            ::oSql:FreeStatement()

         ENDIF

         // Write memo fields

         IF Len(aMemos) > 0
            ::oSql:WriteMemo(::cQualifiedTableName, aBuffer[::hnRecno], SR_DBQUALIFYM(::cRecnoName), aMemos)
         ENDIF

         IF ::aInfo[SR_AINFO_NCACHEBEGIN] == 0 .AND. ::aInfo[SR_AINFO_NCACHEEND] == 0
            ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NCACHEBEGIN] := 1
            ::aInfo[SR_AINFO_NPOSCACHE] := 1
         ENDIF

         ASize(::aCache[::aInfo[SR_AINFO_NPOSCACHE]], ::nFields)
         ACopy(::aLocalBuffer, ::aCache[::aInfo[SR_AINFO_NPOSCACHE]])

         // Sync with other workareas opening the same table

         _SR_ScanExec(Self, {|x|IIf(x:nThisArea != ::nThisArea, ::CheckCache(x), NIL)})

      ELSE
         ::RunTimeErr("5", SR_Msg(5) + ::cFileName)
      ENDIF

   Case lInsert

      IF ::lCanIns

         For i := 1 To ::nFields
            IF SubStr(::aNames[i], 1, 7) == "INDKEY_" .OR. SubStr(::aNames[i], 1, 7) == "INDFOR_"
               Loop
            ENDIF

            nLen := ::aFields[i, SR_FIELD_LEN]
            nDec := ::aFields[i, SR_FIELD_DEC]
            lNull := ::aFields[i, SR_FIELD_NULLABLE]
            lMemo := ::aFields[i, SR_FIELD_TYPE] == "M"
            lML := ::aFields[i, SR_FIELD_MULTILANG]
            IF lMemo .AND. ::aFields[i, SR_FIELD_DOMAIN] == SQL_LONGVARCHARXML
               lMemo := .F.
            ENDIF

            IF lML .AND. HB_IsString(aBuffer[i])
               aBuffer[i] := {SR_SetBaseLang() => aBuffer[i]}
            ENDIF

            IF aBuffer[i] == NIL
               aBuffer[i] := ::aEmptyBuffer[i]
            ENDIF

            IF i == ::hnRecno
               IF !::oSql:lUseSequences .OR. !::lUseSequences
                  IF Empty(::aInfo[SR_AINFO_RECNO])
                     aBuffer[::hnRecno] := ::GetNextRecordNumber()
                     ::aInfo[SR_AINFO_RECNO] := aBuffer[::hnRecno]
                  ELSE
                     aBuffer[::hnRecno] := ::aInfo[SR_AINFO_RECNO]
                  ENDIF
                  IF ::cIns == NIL
                     cRet += IIf(!lFirst, ", ", "( ") + SR_DBQUALIFYM(::aNames[i])
                  ENDIF
                  cVal += IIf(!lFirst, ", ", "( ") + ::QuotedNull(aBuffer[i], .T., NIL, nDec, , lNull, lMemo)
                  lFirst := .F.
               ENDIF
            ELSE
               IF lMemo .OR. lML
                  IF !HB_IsString(aBuffer[i])
                     cMemo := SR_STRTOHEX(HB_Serialize(aBuffer[i]))
                     cMemo := SR_SQL_SERIALIZED_SIGNATURE + Str(Len(cMemo), 10) + cMemo
                  ELSE
                     cMemo := aBuffer[i]
                  ENDIF
                  HB_SYMBOL_UNUSED(cMemo)

                  cMemo := aBuffer[i]
               ELSE
                  cMemo := aBuffer[i]
               ENDIF

               IF ::cIns == NIL
                  cRet += IIf(!lFirst, ", ", "( ") + SR_DBQUALIFYM(::aNames[i])
               ENDIF

               Switch ::aFields[i, SR_FIELD_DOMAIN]
               Case SQL_GUID
                  cVal += IIf(!lFirst, ", ", "( ") + " NEWID() "
                  Exit
#ifdef SQLRDD_TOPCONN
               Case SQL_FAKE_DATE
                  cVal += IIf(!lFirst, ", ", "( ") + "'" + DToS(cMemo) + "' "
                  Exit
               Case SQL_FAKE_NUM
                  cVal += IIf(!lFirst, ", ", "( ") + Str(cMemo, nLen, nDec) + " "
                  Exit
#endif
               Case SQL_LONGVARCHARXML
                  oXml := sr_arraytoXml(cMemo)
#ifdef __XHARBOUR__
                  nlen := Len(oxml:tostring(HBXML_STYLE_NONEWLINE))
                  cVal += IIf(!lFirst, ", ", "( ") + ::QuotedNull(oXml:tostring(HBXML_STYLE_NONEWLINE), .T., IIf(lMemo, NIL, nLen), nDec, , lNull, lMemo)
#else
                  nlen := Len(oxml:tostring(SR_XML_STYLE_NONEWLINE))
                  cVal += IIf(!lFirst, ", ", "( ") + ::QuotedNull(oXml:tostring(SR_XML_STYLE_NONEWLINE), .T., IIf(lMemo, NIL, nLen), nDec, , lNull, lMemo)
#endif
                  Exit
               Case SQL_VARBINARY
                  cVal += IIf(!lFirst, ", ", "( ") + ::QuotedNull(cMemo, .T., IIf(lMemo, NIL, nLen), nDec, , lNull, lMemo)
                  Exit
               SR_OTHERWISE
                  cVal += IIf(!lFirst, ", ", "( ") + ::QuotedNull(cMemo, .T., IIf(lMemo, NIL, nLen), nDec, , lNull, lMemo)
               EndSwitch
               lFirst := .F.
            ENDIF
         Next i

         // Write the index columns

         For nInd := 1 To Len(::aIndexMgmnt)
            IF !Empty(::aIndexMgmnt[nInd, SR_INDEXMAN_COLUMNS])
               IF ::cIns == NIL
                  cRet += IIf(!lFirst, ", ", "( ") + SR_DBQUALIFYM("INDKEY_" + AllTrim(::aIndexMgmnt[nInd, SR_INDEXMAN_COLUMNS]))
               ENDIF
               cKey := (::cAlias)->(SR_ESCAPESTRING(Eval(::aIndexMgmnt[nInd, SR_INDEXMAN_KEY_CODEBLOCK]), ::oSql:nSystemID))
               cVal += IIf(!lFirst, ", E'", "( E'") + cKey + "'"
               ::aLocalBuffer[::aIndexMgmnt[nInd, SR_INDEXMAN_SYNTH_COLPOS]] := cKey
            ENDIF
            IF !Empty(::aIndexMgmnt[nInd, SR_INDEXMAN_FOR_CODEBLOCK])
               IF ::cIns == NIL
                  cRet += IIf(!lFirst, ", ", "( ") + SR_DBQUALIFYM("INDFOR_" + SubStr(::aIndexMgmnt[nInd, SR_INDEXMAN_FOR_EXPRESS], 2, 3))
               ENDIF
               cKey := (::cAlias)->(Eval(::aIndexMgmnt[nInd, SR_INDEXMAN_FOR_CODEBLOCK]))
               cVal += IIf(!lFirst, ", E'", "( E'") + cKey + "'"
               ::aLocalBuffer[::aIndexMgmnt[nInd, SR_INDEXMAN_FOR_COLPOS]] := cKey
            ENDIF
         Next nInd

         aRet := {}

         IF Len(::aOldBuffer) == 0
            ASize(::aOldBuffer, Len(::aLocalBuffer))
         ENDIF
         ACopy(aBuffer, ::aOldBuffer)

         IF ::cIns == NIL
            ::cIns := "INSERT INTO " + ::cQualifiedTableName + " " + cRet + " ) VALUES "
         ENDIF

         IF ::oSql:Execute(::cIns + cVal + " ) " + cIdent, , ::nLogMode) != SQL_SUCCESS
            ::dNextDt := NIL
            Return .F.
         ENDIF

         // If using sequences, try to find the record number

         IF ::oSql:lUseSequences .AND. ::lUseSequences .AND. !::lQuickAppend

            ::oSql:FreeStatement()
            aRet := {}
            Switch ::nSequencePerTable
            Case SEQ_PER_TABLE
               ::oSql:Exec("SELECT currval('" + ::cOwner + LimitLen(::cFileName, 3) + "_SQ')", .F., .T., @aRet)
               IF Len(aRet) > 0
                  aBuffer[::hnRecno] := aRet[1, 1]
               ENDIF
               Exit
            Case SEQ_NOTDEFINED
               ::oSql:Exec("SELECT currval('" + ::cOwner + LimitLen(::cFileName, 3) + "_SQ')", .F., .T., @aRet)
               IF Len(aRet) > 0
                  ::nSequencePerTable := SEQ_PER_TABLE
                  aBuffer[::hnRecno] := aRet[1, 1]
               ELSE
                  ::oSql:Commit()
                  ::nSequencePerTable := SEQ_PER_DATABASE
                  aRet := {}
                  ::oSql:Exec("SELECT currval('SQ_NRECNO')", .F., .T., @aRet)
                  IF Len(aRet) > 0
                     aBuffer[::hnRecno] := aRet[1, 1]
                  ENDIF
               ENDIF
               Exit
            Case SEQ_PER_DATABASE
               ::oSql:Exec("SELECT currval('SQ_NRECNO')", .F., .T., @aRet)
               IF Len(aRet) > 0
                  aBuffer[::hnRecno] := aRet[1, 1]
               ENDIF
            EndSwitch
         ENDIF

         // Write memo fields
         IF Len(aMemos) > 0
            IF (nRet := ::oSql:WriteMemo(::cQualifiedTableName, aBuffer[::hnRecno], SR_DBQUALIFYM(::cRecnoName), aMemos)) != 0
               ::RunTimeErr("10", "Error writing LOB info in table " + ::cFileName + ":" + LTrim(Str(nRet)) + " " + ::oSql:LastError())
            ENDIF
         ENDIF

         // Record should remain Locked

         IF ::aInfo[SR_AINFO_SHARED] .AND. Len(::aLocked) < SR_MAXIMUN_LOCKS
            AAdd(::aLocked, aBuffer[::hnRecno])
         ENDIF

         // Sets info array

         ::lEmptyTable := .F.
         ::aInfo[SR_AINFO_RCOUNT] := aBuffer[::hnRecno]
         ::nLastRecordAded := aBuffer[::hnRecno]

         // Cache insertion is disabled because INSERTED lines usually
         // are discarded by cache engine

         ::aInfo[SR_AINFO_BOF] := .F.
         ::aInfo[SR_AINFO_EOF] := .F.
         ::aInfo[SR_AINFO_BOF_AT] := 0
         ::aInfo[SR_AINFO_EOF_AT] := 0

         ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NCACHEBEGIN] := 1
         ::aInfo[SR_AINFO_NPOSCACHE] := 1
         IF ::aCache[1] == NIL
            ::aCache[1] := Array(Len(::aLocalBuffer))
         ENDIF

         ASize(::aCache[1], ::nFields)
         ACopy(::aLocalBuffer, ::aCache[1])

         _SR_ScanExec(Self, {|x|IIf(x:nThisArea != ::nThisArea, ::CheckCache(x), NIL)})

      ELSE
         SR_MsgLogFile(SR_Msg(3) + ::cFileName)
      ENDIF

   EndCase

   ::aInfo[SR_AINFO_RECNO] := aBuffer[::hnRecno]
   ::aInfo[SR_AINFO_BOF] := .F.
   ::aInfo[SR_AINFO_EOF] := .F.
   ::lNoData := .F.
   ::dNextDt := NIL

   IF ::lCollectingBehavior
      For Each i In ::aSelectList
         IF i == 1
            ::lCollectingBehavior := .F.
            Exit
         ENDIF
      Next
   ENDIF

Return .T.

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:lCanICommitNow()

Return ::oSql:nTransacCount == 0 .AND. ::aInfo[SR_AINFO_SHARED] .AND. Empty(::aLocked)

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:UpdateCache(aResultSet)

   Local uRecord
   Local uVal

   IF ::hnRecno == NIL .OR. ::hnRecno <= 0 .AND. Len(aResultSet) > 0
      Return NIL
   ENDIF

   uRecord := aResultSet[1, ::hnRecno]

   IF SR_SetMultiLang()
      IF ::aInfo[SR_AINFO_RECNO] == uRecord
         For Each uVal In aResultSet[1]
            IF HB_IsHash(::aLocalBuffer[SR_ENUMINDEX(uVal)])
               IF ::aFields[SR_ENUMINDEX(uVal), SR_FIELD_TYPE] $ "CM"
                  (::aLocalBuffer[SR_ENUMINDEX(uVal)])[SR_SetBaseLang()] := PadR(uVal, ::aFields[SR_ENUMINDEX(uVal), SR_FIELD_LEN])
               ELSE
                  (::aLocalBuffer[SR_ENUMINDEX(uVal)])[SR_SetBaseLang()] := uVal
               ENDIF
               ::aOldBuffer[SR_ENUMINDEX(uVal)] := ::aLocalBuffer[SR_ENUMINDEX(uVal)]
            ELSE
               ::aLocalBuffer[SR_ENUMINDEX(uVal)] := uVal
               ::aOldBuffer[SR_ENUMINDEX(uVal)] := uVal
            ENDIF
         Next
      ENDIF
   ELSE
      IF ::aInfo[SR_AINFO_RECNO] == uRecord
         For Each uVal In aResultSet[1]
            ::aLocalBuffer[SR_ENUMINDEX(uVal)] := uVal
            ::aOldBuffer[SR_ENUMINDEX(uVal)] := uVal
         Next
      ENDIF
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:Default()

   IF Len(::aCache) == 0
      ::aInfo[SR_AINFO_BOF] := .T.
      ::aInfo[SR_AINFO_RCOUNT] := 0
      ::aInfo[SR_AINFO_RECNO] := 1
      ::lNoData := .T.
      ::GetBuffer(.T.)
      ::aInfo[SR_AINFO_NPOSCACHE] := 1
   ELSE
      ::aInfo[SR_AINFO_BOF] := .F.
      ::aInfo[SR_AINFO_EOF] := .F.
      ::aInfo[SR_AINFO_RCOUNT] := ::nLastRec
      ::lNoData := .F.
      ::GetBuffer(.F.)                        // Use the first record
      IF ::hnRecno != NIL .AND. ::hnRecno != 0
         ::aInfo[SR_AINFO_RECNO] := ::aLocalBuffer[::hnRecno]
      ELSE
         ::aInfo[SR_AINFO_RECNO] :=  ::aInfo[SR_AINFO_NPOSCACHE]
      ENDIF
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:SolveSQLFilters(cAliasSQL)

   Local cRet := ""
   Local cFlt

   DEFAULT cAliasSQL TO ""

   IF !Empty(cAliasSQL) .AND. Right(cAliasSQL, 1) != "."
      cAliasSQL += "."
   ENDIF
   For Each cFlt In ::aFilters
      cFlt := StrTran(cFlt, "<ALIAS>.", cAliasSQL)
      BEGIN SEQUENCE
         IF Empty(cRet)
            IF SR_EvalFilters()
               cRet := &cFlt
            ELSE
               cRet := cFlt
            ENDIF
         ELSE
            IF SR_EvalFilters()
               cRet += " AND " + &cFlt
            ELSE
               cRet += " AND " + cFlt
            ENDIF
         ENDIF
      RECOVER
         ::RunTimeErr("10", SR_Msg(10) + ::cFileName + " - " + cFlt)
      END SEQUENCE
   Next
Return cRet

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:Refresh(lGoCold)

   Local i
   Local nMax := 0
   Local nAllocated
   Local n
   Local lRecnoAdded := .F.

   DEFAULT lGoCold TO .T.

   IF lGoCold
      ::sqlGoCold()     // writes any change in the buffer to the database
   ELSE
      ::aInfo[SR_AINFO_HOT] := .F.
      ::GetBuffer(.T.)         // Clean Buffer
   ENDIF

   IF ::lISAM

      ::aInfo[SR_AINFO_BOF_AT] := 0
      ::aInfo[SR_AINFO_EOF_AT] := 0

      IF !( ::aInfo[SR_AINFO_EOF] .AND. ::aInfo[SR_AINFO_BOF])
         ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NCACHEBEGIN] := 1
         ::aInfo[SR_AINFO_NPOSCACHE] := 1
         ACopy(::aLocalBuffer, ::aCache[1])
      ELSE
         ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NCACHEBEGIN] := 0
         ::aInfo[SR_AINFO_NPOSCACHE] := 0
      ENDIF

      For i := 1 To Len(::aIndex)
         ::aIndex[i, SR_AINDEX_ORDER_SKIP_UP] := NIL
         ::aIndex[i, SR_AINDEX_ORDER_SKIP_DOWN] := NIL
      Next i

   ELSE

      ::IniFields(.T., .T.)

      // Load the cache to ::aCache

      ASize(::aCache, SR_ARRAY_BLOCK2)
      nAllocated := SR_ARRAY_BLOCK2
      n := 0

      IF ::hnRecno == NIL
         ::hnRecno := ::nFields + 1
         ::nFields ++
         ::lCanUpd := .F.
         ::lCanIns := .F.
         ::lCanDel := .F.
         lRecnoAdded := .T.
         AAdd(::aNames, ::cRecnoName)
         AAdd(::aFields, {::cRecnoName, "N", 15, 0})
         AAdd(::aEmptyBuffer, 0)
      ENDIF

      Do While (::oSql:Fetch(, .F., ::aFields)) == SQL_SUCCESS
         n ++
         IF n > nAllocated
            Switch nAllocated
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

            ASize(::aCache, nAllocated)
         ENDIF

         ::aCache[n] := Array(::nFields)

         For i := 1 To ::nFields
            IF lRecnoAdded .AND. i == ::nFields
               ::aCache[n, i] := n
               nMax := n
            ELSE
               ::aCache[n, i] := ::oSql:FieldGet(i, ::aFields, .F.)
            ENDIF
            IF !lRecnoAdded .AND. i == ::hnRecno
               nMax := Max(nMax, ::aCache[n, i])
            ENDIF
         Next i
      EndDo

      ASize(::aCache, n)
      ::nLastRec := nMax
      ::aInfo[SR_AINFO_NPOSCACHE] := Min(::aInfo[SR_AINFO_NPOSCACHE], Len(::aCache))
      ::aInfo[SR_AINFO_FCOUNT] := ::nFields
      ::aInfo[SR_AINFO_FOUND] := .F.
      ::aInfo[SR_AINFO_RCOUNT] := nMax

      ::Default()

   ENDIF

   ::LineCount()
   ::nLastRefresh := Seconds()

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:GetBuffer(lClean, nCache)

   DEFAULT lClean TO .F.
   DEFAULT nCache TO ::aInfo[SR_AINFO_NPOSCACHE]

   IF Len(::aLocalBuffer) < ::nFields
      ASize(::aLocalBuffer, ::nFields)
   ENDIF

   IF !lClean .AND. (nCache == 0 .OR. Len(::aCache) == 0 .OR. nCache > Len(::aCache) .OR. Len(::aCache[nCache]) < ::nFields)
      lClean := .T.
   ENDIF

   IF !lClean
      IF ::lISAM
         ACopy(::aCache[nCache], ::aLocalBuffer)
         ::aInfo[SR_AINFO_RECNO] := ::aCache[nCache, ::hnRecno]
      ELSE
         ACopy(::aCache[nCache], ::aLocalBuffer)
         IF ::hnRecno != NIL .AND. ::hnRecno != 0
            ::aInfo[SR_AINFO_RECNO] := ::aCache[nCache, ::hnRecno]
         ELSE
            ::aInfo[SR_AINFO_RECNO] := nCache
         ENDIF
         ::aInfo[SR_AINFO_NPOSCACHE] := nCache
      ENDIF
      IF ::hnDeleted > 0 .AND. ::aLocalBuffer[::hnDeleted] != NIL
         ::aInfo[SR_AINFO_DELETED] := ::aLocalBuffer[::hnDeleted] $ "T*"
      ELSE
         ::aInfo[SR_AINFO_DELETED] := .F.
      ENDIF
   ELSE
      AEval(::aLocalBuffer, {|x, i|HB_SYMBOL_UNUSED(x), ::aLocalBuffer[i] := ::aEmptyBuffer[i]})
      IF !::lISAM
         ::aInfo[SR_AINFO_NPOSCACHE] := Len(::aCache) + 1
      ENDIF
      ::aInfo[SR_AINFO_DELETED] := .F.
      ::aInfo[SR_AINFO_RECNO] := ::aInfo[SR_AINFO_RCOUNT] + 1
      ::aInfo[SR_AINFO_EOF] := .T.
   ENDIF

   // Take a picture of the buffer

   IF Len(::aOldBuffer) == 0
      ASize(::aOldBuffer, Len(::aLocalBuffer))
   ENDIF

   ACopy(::aLocalBuffer, ::aOldBuffer)

Return ::aLocalBuffer

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:IniFields(lReSelect, lLoadCache, aInfo)

   Local cName
   Local n
   Local cWhere
   Local lHaveInfoCache
   Local aML
   Local aFlds := {}
#ifdef SQLRDD_TOPCONN
   Local nPos
#endif

   HB_SYMBOL_UNUSED(aFlds)

   DEFAULT lLoadCache TO .F.

   lHaveInfoCache := aInfo != NIL .AND. aInfo[SR_CACHEINFO_AFIELDS] != NIL

   IF !::lISAM
      IF Empty(::cCustomSQL)
         ::cFltUsr := ::SolveSQLFilters("A")
         cWhere := ::SolveRestrictors()
         IF !Empty(cWhere)
            cWhere := " WHERE " + cWhere
         ENDIF
      ENDIF
   ENDIF

   ::hnRecno := 0
   ::hnDeleted := 0
   ::aIniFields := {}

   IF ::oSql:oSqlTransact == NIL .OR. (!::lISAM)
      ::aFields := ::oSql:IniFields(lReSelect, ::cQualifiedTableName, ::cCustomSQL, lLoadCache, cWhere, ::cRecnoName, ::cDeletedName)
   ELSE
      ::aFields := ::oSql:oSqlTransact:IniFields(lReSelect, ::cQualifiedTableName, ::cCustomSQL, lLoadCache, cWhere, ::cRecnoName, ::cDeletedName)
      ::oSql:oSqlTransact:Commit()
   ENDIF

   IF ::aFields == NIL
      Return NIL
   ENDIF

   ::nFields := Len(::aFields)
   ::aInfo[SR_AINFO_FCOUNT] := ::nFields
   ::aNames := Array(::nFields)
   ::aNamesLower := Array(::nFields)

   ASize(::aEmptyBuffer, ::nFields)
   ASize(::aSelectList, ::nFields)
   aFill(::aSelectList, 0)

   IF !::lISAM
      ASize(::aLocalBuffer, ::nFields)
   ENDIF

#ifdef SQLRDD_TOPCONN

   IF ::oSQL:nTCCompat > 0

      nPos := hb_HPos(::oSql:aFieldModifier, ::cFileName)

      IF nPos > 0
#ifdef __XHARBOUR__
         aFlds := HGETVALUEAT(::oSql:aFieldModifier, nPos)
#else
         aFlds := hb_HValueAt(::oSql:aFieldModifier, nPos)
#endif
      ENDIF

      For n := 1 To ::nFields
         cName := Upper(AllTrim(::aFields[n, SR_FIELD_NAME]))
         ASize(::aFields[n], SR_FIELD_INFO_SIZE)
         ::aFields[n, SR_FIELD_MULTILANG] := .F.
         ::aFields[n, SR_FIELD_ENUM] := n
         ::aFields[n, SR_FIELD_WAOFFSET] := 0

         IF ::aFields[n, SR_FIELD_TYPE] == "M" .AND. SR_SetMultiLang()
            aML := SR_GetMLHash(::cFileName, ::aFields[n, SR_FIELD_NAME])
            IF aML != NIL
               ::aFields[n, SR_FIELD_TYPE] := aML[3]
               ::aFields[n, SR_FIELD_LEN] := Val(aML[4])
               ::aFields[n, SR_FIELD_MULTILANG] := .T.
            ENDIF
         ENDIF

         IF cName == ::cRecnoName .OR. cName == "SR_RECNO"
            ::hnRecno := n
            IF ::cRecnoName != SR_RecnoName() .OR. !SR_SetHideRecno()
               AAdd(::aIniFields, {::aFields[n, SR_FIELD_NAME], ::aFields[n, SR_FIELD_TYPE], ::aFields[n, SR_FIELD_LEN], ::aFields[n, SR_FIELD_DEC], n})
               ::aFields[n, SR_FIELD_WAOFFSET] := Len(::aIniFields)
            ENDIF
         ELSEIF cName == ::cDeletedName
            ::hnDeleted := n
            ::aFields[n, SR_FIELD_NULLABLE] := .F. // NOT NULL
         ELSEIF cName == "DT__HIST" .AND. ::lISAM
            ::nPosDtHist := n
            ::lHistoric := .T.

            IF !SR_SetHideHistoric()
               AAdd(::aIniFields, {::aFields[n, SR_FIELD_NAME], ::aFields[n, SR_FIELD_TYPE], ::aFields[n, SR_FIELD_LEN], ::aFields[n, SR_FIELD_DEC], n})
               ::aFields[n, SR_FIELD_WAOFFSET] := Len(::aIniFields)
            ENDIF
         ELSEIF cName == ::cColPK
            ::nPosColPK := n
            AAdd(::aIniFields, {::aFields[n, SR_FIELD_NAME], ::aFields[n, SR_FIELD_TYPE], ::aFields[n, SR_FIELD_LEN], ::aFields[n, SR_FIELD_DEC], n})
            ::aFields[n, SR_FIELD_WAOFFSET] := Len(::aIniFields)
         ELSEIF SubStr(cName, 1, 7) == "INDKEY_" .OR. SubStr(cName, 1, 7) == "INDFOR_"
            // Ignore these columns
         ELSEIF cName == "R_E_C_N_O_"
            ::cRecnoName := "R_E_C_N_O_"
            ::hnRecno := n
            ::nTCCompat := 2
            IF ::cRecnoName != SR_RecnoName() .OR. !SR_SetHideRecno()
               AAdd(::aIniFields, {::aFields[n, SR_FIELD_NAME], ::aFields[n, SR_FIELD_TYPE], ::aFields[n, SR_FIELD_LEN], ::aFields[n, SR_FIELD_DEC], n})
               ::aFields[n, SR_FIELD_WAOFFSET] := Len(::aIniFields)
            ENDIF
            // Fix record numbering to work like TopConnect
            SR_SetNextRecordBlock({|oWA|SR_TCNextRecord(oWA)})
            ::lUseSequences := .F.
         ELSEIF cName == "D_E_L_E_T_"
            ::cDeletedName := "D_E_L_E_T_"
            ::hnDeleted := n
         ELSEIF cName == "R_E_C_D_E_L_"
            ::nTCCompat := 4
            // Ignore this column
         ELSE
            nPos := AScan(aFlds, {|x|Upper(AllTrim(x[1])) == cName})
            IF nPos > 0
               IF aFlds[nPos, 2] == "P"
                  ::aFields[n, SR_FIELD_TYPE] := "N"
                  ::aFields[n, SR_FIELD_LEN] := Val(aFlds[nPos, 3])
                  ::aFields[n, SR_FIELD_DEC] := Val(aFlds[nPos, 4])
                  ::aFields[n, SR_FIELD_DOMAIN] := SQL_FAKE_NUM
               ELSEIF aFlds[nPos, 2] == "D"
                  IF ::aFields[n, SR_FIELD_TYPE] != "D"
                     ::aFields[n, SR_FIELD_TYPE] := "D"
                     ::aFields[n, SR_FIELD_LEN] := 8
                     ::aFields[n, SR_FIELD_DOMAIN] := SQL_FAKE_DATE
                  ENDIF
               ENDIF
            ENDIF
            AAdd(::aIniFields, {::aFields[n, SR_FIELD_NAME], ::aFields[n, SR_FIELD_TYPE], ::aFields[n, SR_FIELD_LEN], ::aFields[n, SR_FIELD_DEC], n})
            ::aFields[n, SR_FIELD_WAOFFSET] := Len(::aIniFields)
         ENDIF

         ::aNames[n] := cName

         IF ::aFields[n, SR_FIELD_MULTILANG] .AND. SR_SetMultiLang()
            ::aEmptyBuffer[n] := hb_Hash()
         ELSE
            ::aEmptyBuffer[n] := SR_BlankVar(::aFields[n, SR_FIELD_TYPE], ::aFields[n, SR_FIELD_LEN], ::aFields[n, SR_FIELD_DEC])
         ENDIF

      Next n

      IF ::nTCCompat > 0
         For n := 1 To ::nFields
            ::aFields[n, SR_FIELD_NULLABLE] := .F.
         Next n
      ENDIF

   ELSE

#endif

      For n := 1 To ::nFields
         cName := ::aFields[n, SR_FIELD_NAME]
         ASize(::aFields[n], SR_FIELD_INFO_SIZE)
         ::aFields[n, SR_FIELD_MULTILANG] := .F.
         ::aFields[n, SR_FIELD_ENUM] := n
         ::aFields[n, SR_FIELD_WAOFFSET] := 0

         IF ::aFields[n, SR_FIELD_TYPE] == "M" .AND. SR_SetMultiLang()
            aML := SR_GetMLHash(::cFileName, ::aFields[n, SR_FIELD_NAME])
            IF aML != NIL
               ::aFields[n, SR_FIELD_TYPE] := aML[3]
               ::aFields[n, SR_FIELD_LEN] := Val(aML[4])
               ::aFields[n, SR_FIELD_MULTILANG] := .T.
            ENDIF
         ENDIF

         IF cName == ::cRecnoName .OR. cName == "SR_RECNO"
            ::cRecnoName := cName
            ::hnRecno := n
            IF ::cRecnoName != SR_RecnoName() .OR. !SR_SetHideRecno()
               AAdd(::aIniFields, {::aFields[n, SR_FIELD_NAME], ::aFields[n, SR_FIELD_TYPE], ::aFields[n, SR_FIELD_LEN], ::aFields[n, SR_FIELD_DEC], n})
               ::aFields[n, SR_FIELD_WAOFFSET] := Len(::aIniFields)
            ENDIF
         ELSEIF cName == ::cDeletedName
            ::hnDeleted := n
            ::aFields[n, SR_FIELD_NULLABLE] := .F. // NOT NULL
         ELSEIF cName == "DT__HIST" .AND. ::lISAM
            ::nPosDtHist := n
            ::lHistoric := .T.

            IF !SR_SetHideHistoric()
               AAdd(::aIniFields, {::aFields[n, SR_FIELD_NAME], ::aFields[n, SR_FIELD_TYPE], ::aFields[n, SR_FIELD_LEN], ::aFields[n, SR_FIELD_DEC], n})
               ::aFields[n, SR_FIELD_WAOFFSET] := Len(::aIniFields)
            ENDIF
         ELSEIF cName == ::cColPK
            ::nPosColPK := n
            AAdd(::aIniFields, {::aFields[n, SR_FIELD_NAME], ::aFields[n, SR_FIELD_TYPE], ::aFields[n, SR_FIELD_LEN], ::aFields[n, SR_FIELD_DEC], n})
            ::aFields[n, SR_FIELD_WAOFFSET] := Len(::aIniFields)
         ELSEIF SubStr(cName, 1, 7) == "INDKEY_" .OR. SubStr(cName, 1, 7) == "INDFOR_"
            // Ignore these columns
            // Culik are we in sqlex? if yes, we need to return this fields to query also
            IF RDDNAME() == "SQLEX"
               AAdd(::aIniFields, {::aFields[n, SR_FIELD_NAME], ::aFields[n, SR_FIELD_TYPE], ::aFields[n, SR_FIELD_LEN], ::aFields[n, SR_FIELD_DEC], n})
               ::aFields[n, SR_FIELD_WAOFFSET] := Len(::aIniFields)
            ENDIF

         ELSE
            AAdd(::aIniFields, {::aFields[n, SR_FIELD_NAME], ::aFields[n, SR_FIELD_TYPE], ::aFields[n, SR_FIELD_LEN], ::aFields[n, SR_FIELD_DEC], n})
            ::aFields[n, SR_FIELD_WAOFFSET] := Len(::aIniFields)
         ENDIF

         ::aNames[n] := cName

         IF ::aFields[n, SR_FIELD_MULTILANG] .AND. SR_SetMultiLang()
            ::aEmptyBuffer[n] := hb_Hash()
         ELSE
            ::aEmptyBuffer[n] := SR_BlankVar(::aFields[n, SR_FIELD_TYPE], ::aFields[n, SR_FIELD_LEN], ::aFields[n, SR_FIELD_DEC])
         ENDIF

      Next n

#ifdef SQLRDD_TOPCONN

   ENDIF

#endif

   IF ::lHistoric .AND. ::nPosColPK == NIL
      ::nPosColPK := ::hnRecno
      ::cColPK := ::cRecnoName
   ENDIF

   IF ::hnRecno == NIL .AND. ::lISAM
      // Let's try some *magic*

      aFlds := {}
      HB_SYMBOL_UNUSED(aFlds)

      IF Empty(::hnRecno)
         ::RuntimeErr("24", SR_Msg(24) + ::cRecnoName  + " / " + ::cFileName)
      ENDIF
   ENDIF

   IF !lHaveInfoCache .AND. aInfo != NIL
      aInfo[SR_CACHEINFO_AFIELDS] := AClone(::aFields)
      aInfo[SR_CACHEINFO_ANAMES] := AClone(::aNames)
      aInfo[SR_CACHEINFO_ABLANK] := AClone(::aEmptyBuffer)
      aInfo[SR_CACHEINFO_HNRECNO] := ::hnRecno
      aInfo[SR_CACHEINFO_HNDELETED] := ::hnDeleted
      aInfo[SR_CACHEINFO_INIFIELDS] := AClone(::aIniFields)
      aInfo[SR_CACHEINFO_HNPOSDTHIST] := ::nPosDtHist
      aInfo[SR_CACHEINFO_HNCOLPK] := ::nPosColPK
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlGoBottom()

   Local cJoin1
   Local cJoin3
   Local cTemp := ""
   Local i

   IF ::lCollectingBehavior
      For Each i In ::aSelectList
         IF i == 1
            ::lCollectingBehavior := .F.
            Exit
         ENDIF
      Next
   ENDIF

   ::aInfo[SR_AINFO_DETECT1_COUNT] := 0

   IF ::lISAM

      cJoin1 := " " + ::cQualifiedTableName + " A "
      cJoin3 := ::GetSelectList()
      ::aInfo[SR_AINFO_SKIPCOUNT] := 0

      IF !Empty(cTemp := ::SolveRestrictors())
         cTemp := " WHERE " + cTemp
      ENDIF

      ::ResetStatistics()

      IF ::aInfo[SR_AINFO_INDEXORD] > 0 .AND. ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_VIRTUAL_INDEX_NAME] != NIL
         cTemp += IIf(" WHERE " $ cTemp, " AND ", " WHERE ") + "(" + ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_VIRTUAL_INDEX_EXPR] + " <= 'zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz' AND ROWNUM <= " + Str(::nCurrentFetch+1) + ") "
         ::oSql:Execute('SELECT /*+ INDEX( A D$' + ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_VIRTUAL_INDEX_NAME] + ") */ " + cJoin3 + "FROM" + cJoin1 + cTemp + IIf(::oSql:lComments, " /* GoBottom */", ""))
      ELSE
         ::oSql:Execute("SELECT" + Eval(::Optmizer_ns, ::nCurrentFetch) + cJoin3 + "FROM" + cJoin1 + cTemp + ::OrderBy(NIL, .F.) + Eval(::Optmizer_ne, ::nCurrentFetch) + IIf(::oSql:lComments, " /* GoBottom */", ""))
      ENDIF

      ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NCACHEBEGIN] := 0
      ::aInfo[SR_AINFO_NPOSCACHE] := 0

      ::FirstFetch(SR_ORD_DIR_BWD)
      ::oSql:FreeStatement()

      IF !::lNoData
         ::aInfo[SR_AINFO_EOF_AT] := ::aLocalBuffer[::hnRecno]
      ENDIF

      IF ::lEmptyTable .OR. ::lNoData
         ::aInfo[SR_AINFO_BOF] := .T.
         ::aInfo[SR_AINFO_EOF] := .T.
      ELSE
         ::aInfo[SR_AINFO_BOF] := .F.
         ::aInfo[SR_AINFO_EOF] := .F.
         ::aInfo[SR_AINFO_NPOSCACHE] := (SR_CACHE_PAGE_SIZE * 3)
      ENDIF

   ELSE

      IF ::lNoData
         Return NIL
      ELSE
         ::Stabilize()
         ::aInfo[SR_AINFO_BOF] := .F.
         ::aInfo[SR_AINFO_EOF] := .F.
      ENDIF

      IF !::aInfo[SR_AINFO_REVERSE_INDEX]
         ::GetBuffer(.F., Len(::aCache))
         ::Normalize(-1)
      ELSE
         ::GetBuffer(.F., 1)
         ::Normalize(1)
      ENDIF

   ENDIF

   IF ::hnDeleted > 0 .AND. ::aLocalBuffer[::hnDeleted] != NIL
     ::aInfo[SR_AINFO_DELETED] := ::aLocalBuffer[::hnDeleted] $ "T*"
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlGoCold()

   IF ::aInfo[SR_AINFO_HOT] .AND. IIf(::hnDeleted > 0, .T.,  !::aInfo[SR_AINFO_DELETED])
      ::WriteBuffer(::aInfo[SR_AINFO_ISINSERT], ::aLocalBuffer)
   ENDIF

Return .F.

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlGoTo(uRecord, lNoOptimize)

   Local nCache
   Local cGoTo
   Local i
   Local cJoin1
   Local cJoin3

   DEFAULT lNoOptimize TO .F.

   ::aInfo[SR_AINFO_FOUND] := .F.

   IF ::lCollectingBehavior
      For Each i In ::aSelectList
         IF i == 1
            ::lCollectingBehavior := .F.
            Exit
         ENDIF
      Next
   ENDIF

   // Optimizing DBGoTo(RecNo())

   IF !lNoOptimize .AND. (uRecord == ::aInfo[SR_AINFO_RECNO] .AND. !::aInfo[SR_AINFO_ISINSERT] .AND. !( ::aInfo[SR_AINFO_BOF] .AND. ::aInfo[SR_AINFO_EOF]))
      // ::aInfo[SR_AINFO_EOF] := .F.
      ::aInfo[SR_AINFO_BOF] := .F.
      Return NIL
   ENDIF

   ::aInfo[SR_AINFO_SKIPCOUNT] := 0
   ::aInfo[SR_AINFO_DETECT1_COUNT] := 0

   IF Empty(uRecord) .OR. ( HB_IsNumeric(uRecord) .AND. uRecord == LASTREC_POS + 1)
      ::GetBuffer(.T.)
      IF ::aInfo[SR_AINFO_ISINSERT]
         ::aInfo[SR_AINFO_RECNO] := ::GetNextRecordNumber()
         ::aLocalBuffer[::hnRecno] := ::aInfo[SR_AINFO_RECNO]
      ENDIF
      ::aInfo[SR_AINFO_BOF] := .T. // Bug fixed in feb 2009, BOF should be TRUE as well as EOF
                                // if DBGoTo(invalidRecord)
      Return NIL
   ELSE
      IF ::lISAM

         IF ::aInfo[SR_AINFO_NCACHEBEGIN] > 0 .AND. ::aInfo[SR_AINFO_BOF_AT] > 0 .AND. ::aCache[::aInfo[SR_AINFO_NCACHEBEGIN]] != NIL .AND. Len(::aCache[::aInfo[SR_AINFO_NCACHEBEGIN]]) > 0
            IF ::aCache[::aInfo[SR_AINFO_NCACHEBEGIN], ::hnRecno] == uRecord
               ::aInfo[SR_AINFO_NPOSCACHE] := ::aInfo[SR_AINFO_NCACHEBEGIN]
               ::GetBuffer()
               ::aInfo[SR_AINFO_EOF] := .F.
               ::aInfo[SR_AINFO_BOF] := .F.
               Return NIL
            ENDIF
         ENDIF

         cJoin1 := " " + ::cQualifiedTableName + " A "
         cJoin3 := ::GetSelectList()
         cGoTo := "SELECT" + ::Optmizer_1s + cJoin3 + "FROM" + cJoin1 + " WHERE A." + SR_DBQUALIFYM(::cRecnoName) + " = "

         ::oSql:Execute(cGoTo + ::Quoted(uRecord, , 18, 0) + " " + IIf(::oSql:lComments, " /* GoTo */", ""))
         ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NCACHEBEGIN] := 0
         ::aInfo[SR_AINFO_NPOSCACHE] := 0

         ::FirstFetch()
         ::oSql:FreeStatement()

         IF ::lNoData
            IF SR_ErrorOnGotoToInvalidRecord()
               ::RuntimeErr("6", SR_Msg(6) + ::Quoted(uRecord, , 15, 0))
            ELSE
               ::GetBuffer(.T.)
               ::aInfo[SR_AINFO_BOF] := .T. // Bug fixed in feb 2009, BOF should be TRUE as well as EOF
                                         // if DBGoTo(invalidRecord)
            ENDIF
         ELSE
            ::aInfo[SR_AINFO_EOF] := .F.
            ::aInfo[SR_AINFO_BOF] := .F.
         ENDIF
      ELSE
         nCache := AScan(::aCache, {|x|x[::hnRecno] == uRecord})
         IF nCache == 0 .AND. SR_ErrorOnGotoToInvalidRecord()
            ::RuntimeErr("6", SR_Msg(6) + ::Quoted(uRecord, , 15, 0))
         ELSE
            ::GetBuffer(.F., nCache)
            ::aInfo[SR_AINFO_EOF] := .F.
            ::aInfo[SR_AINFO_BOF] := .F.
         ENDIF
      ENDIF
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlGoTop()

   Local cJoin1
   Local cJoin3
   Local cTemp
   Local i

   IF ::lCollectingBehavior
      For Each i In ::aSelectList
         IF i == 1
            ::lCollectingBehavior := .F.
            Exit
         ENDIF
      Next
   ENDIF

   ::aInfo[SR_AINFO_DETECT1_COUNT] := 0

   IF ::lISAM
      cJoin1 := " " + ::cQualifiedTableName + " A "
      cJoin3 := ::GetSelectList()
      ::aInfo[SR_AINFO_SKIPCOUNT] := 0

      IF !Empty(cTemp := ::SolveRestrictors())
         cTemp := " WHERE " + cTemp
      ENDIF

      ::ResetStatistics()

      IF ::aInfo[SR_AINFO_INDEXORD] > 0 .AND. ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_VIRTUAL_INDEX_NAME] != NIL
         cTemp += IIf(" WHERE " $ cTemp, " AND ", " WHERE ") + "(" + ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_VIRTUAL_INDEX_EXPR] + " >= ' ' AND ROWNUM <= " + Str(::nCurrentFetch+1) + ") "
         ::oSql:Execute('SELECT /*+ INDEX( A A$' + ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_VIRTUAL_INDEX_NAME] + ") */ " + cJoin3 + "FROM" + cJoin1 + cTemp + IIf(::oSql:lComments, " /* GoTop */", ""))
      ELSE
         ::oSql:Execute("SELECT" + Eval(::Optmizer_ns, ::nCurrentFetch) + cJoin3 + "FROM" + cJoin1 + cTemp + ::OrderBy(NIL, .T.) + Eval(::Optmizer_ne, ::nCurrentFetch) + IIf(::oSql:lComments, " /* GoTop */", ""))
      ENDIF

      ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NCACHEBEGIN] := 0
      ::aInfo[SR_AINFO_NPOSCACHE] := 0
      ::FirstFetch(SR_ORD_DIR_FWD)

      ::oSql:FreeStatement()

      IF !::lNoData
         ::aInfo[SR_AINFO_BOF_AT] := ::aLocalBuffer[::hnRecno]
      ENDIF

     IF ::lEmptyTable .OR. ::lNoData
         ::aInfo[SR_AINFO_BOF] := .T.
         ::aInfo[SR_AINFO_EOF] := .T.
      ELSE
         ::aInfo[SR_AINFO_BOF] := .F.
         ::aInfo[SR_AINFO_EOF] := .F.
         ::aInfo[SR_AINFO_NPOSCACHE] := 1
      ENDIF

   ELSE

      // ALL_IN_CACHE

      IF ::lNoData
         Return NIL
      ELSE
         ::Stabilize()
         ::aInfo[SR_AINFO_BOF] := .F.
         ::aInfo[SR_AINFO_EOF] := .F.
      ENDIF

      IF !::aInfo[SR_AINFO_REVERSE_INDEX]
         ::GetBuffer(.F., 1)
         ::Normalize(1)
      ELSE
         ::GetBuffer(.F., Len(::aCache))
         ::Normalize(-1)
      ENDIF

   ENDIF

   IF ::hnDeleted > 0 .AND. ::aLocalBuffer[::hnDeleted] != NIL
      ::aInfo[SR_AINFO_DELETED] := ::aLocalBuffer[::hnDeleted] $ "T*"
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlGoPhantom()

   ::sqlGoCold()
   ::GetBuffer(.T.)
   ::aInfo[SR_AINFO_FOUND] := .F.

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlSeek(uKey, lSoft, lLast)

   Local nLenKey
   Local cPart
   Local nCons
   Local nLen
   Local i
   Local cType
   Local lPartialSeek := .F.
   Local cRet := ""
   Local nFDec
   Local nFLen
   Local nThis
   Local cSep
   Local cSql
   Local cQot
   Local cNam
   Local aTemp
   Local cTemp
   Local cJoin1
   Local cJoin3
   Local lNull
   Local uSet
   Local cField
   Local nfieldPos
   Local lLikeSep := .F.
   Local cKeyValue
   Local aFld

   IF ::lCollectingBehavior
      For Each i In ::aSelectList
         IF i == 1
            ::lCollectingBehavior := .F.
            Exit
         ENDIF
      Next
   ENDIF

   ::nPartialDateSeek := 0
   ::sqlGoCold()

   DEFAULT lSoft TO .F.

   ::aInfo[SR_AINFO_FOUND] := .F.
   ::aInfo[SR_AINFO_DETECT1_COUNT] := 0

   // reset static data

   ::aQuoted := {}
   ::aDat := {}
   ::aPosition := {}
   ::aSeekXF := {}

   IF ::lNoData .AND. (!::lISAM)
      Return NIL
   ENDIF

   IF ::aInfo[SR_AINFO_INDEXORD] == 0
      ::RuntimeErr("20")
      Return NIL
   ENDIF

   ::aInfo[SR_AINFO_SKIPCOUNT] := 0
   uSet := Set(_SET_EXACT, .F.)

   IF ::lISAM

      Switch ValType(uKey)

      Case "N"
      Case "D"
      Case "L"
      Case "T"

         lNull := ::IndexFieldNul(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, 1])
         nFDec := ::IndexFieldDec(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, 1])
         nFLen := ::IndexFieldLen(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, 1])

         cRet := " WHERE (( "

         IF "INDKEY_" $ ::aNames[::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, 1, 2]] .AND. HB_IsNumeric(uKey)
            cField :=  Upper(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_KEY])
            IF "VAL(" $ CFIELD
               CfIELD := StrTran(CfIELD, "VAL(", "")
               CfIELD := StrTran(CfIELD, ")", "")
               nfieldPos := AScan(::aFields, {|x|x[1] == cField})
               IF nFieldPos >0
                  cKeyValue := Str(uKey, ::aFields[nFieldPos, SR_FIELD_LEN]) + "%"
                  lLikeSep := .T.
               ENDIF
            ENDIF
         ENDIF
         IF !Empty(cKeyValue)
            cQot := ::QuotedNull(cKeyValue, , nFLen, nFDec, , lNull)
         ELSE
            cQot := ::QuotedNull(uKey, , nFLen, nFDec, , lNull)
         ENDIF

         IF ::aInfo[SR_AINFO_REVERSE_INDEX] .OR. lLast
            cSep := IIf(cQot == "NULL", " IS ", IIf(lSoft, " <= ", IIf(lLikeSep, " Like ", " = ")))
         ELSE
            cSep := IIf(cQot == "NULL", " IS ", IIf(lSoft, " >= ", IIf(lLikeSep, " Like ", " = ")))
         ENDIF

         cNam := ::IndexFieldSQL(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, 1])

         AAdd(::aPosition, ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, 1, 2])
         AAdd(::aQuoted, ::QuotedNull(uKey))
         AAdd(::aSeekXF, NIL)
         IF lLikeSep
            AAdd(::aDat, Str(uKey, ::aFields[nFieldPos, SR_FIELD_LEN]))
         ELSE
            AAdd(::aDat, uKey)
         ENDIF

         // If Null, we don't need WHERE clause on Soft Seeks
         // culik, we have an indkey_xxxx and seek value is number, we convert to string
         IF !IsNull(cQot) .OR. !lSoft
            cRet += cNam + cSep + cQot +  " "
         ENDIF

         cTemp := ::SolveRestrictors()

         IF cRet == " WHERE (( "
            IF Empty(cTemp)
               cRet := ""
            ELSE
               cRet := " WHERE " + cTemp
            ENDIF
         ELSE
            cRet += ")) "
            IF !Empty(cTemp)
               cRet += " AND " + cTemp
            ENDIF
         ENDIF

         cJoin1 := " " + ::cQualifiedTableName + " A "
         cJoin3 := ::GetSelectList()

         IF ::lFetchAll
            //::oSql:Execute("SELECT" + Eval(::Optmizer_ns, Max(::nCurrentFetch, 50)) + cJoin3 + "FROM" + cJoin1 + cRet + ::OrderBy(NIL, .T.) + Eval(::Optmizer_ne, Max(::nCurrentFetch, 50)) + IIf(::oSql:lComments, " /* " + IIf(lSoft, "Soft", "") + "Seek " + Str(::aInfo[SR_AINFO_INDEXORD]) + " */", ""))
            ::oSql:Execute("SELECT" + Eval(::Optmizer_ns, Max(::nCurrentFetch, 50)) + cJoin3 + "FROM" + cJoin1 + cRet + ::OrderBy(NIL, IIf(lLast, .F., .T.)) + Eval(::Optmizer_ne, Max(::nCurrentFetch, 50)) + IIf(::oSql:lComments, " /* " + IIf(lSoft, "Soft", "") + "Seek " + Str(::aInfo[SR_AINFO_INDEXORD]) + " */", ""))
         ELSE
            //::oSql:Execute("SELECT" + ::Optmizer_1s + cJoin3 + "FROM" + cJoin1 + cRet + ::OrderBy(NIL, .T.) + ::Optmizer_1e + IIf(::oSql:lComments, " /* " + IIf(lSoft, "Soft", "") + "Seek " + Str(::aInfo[SR_AINFO_INDEXORD]) + " */", ""))
            ::oSql:Execute("SELECT" + ::Optmizer_1s + cJoin3 + "FROM" + cJoin1 + cRet + ::OrderBy(NIL, IIf(lLast, .F., .T.)) + ::Optmizer_1e + IIf(::oSql:lComments, " /* " + IIf(lSoft, "Soft", "") + "Seek " + Str(::aInfo[SR_AINFO_INDEXORD]) + " */",""))
         ENDIF

         Exit

      Case "C"

         nLen := Max(Len(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS]) - 1, 1)      // Esse -1 � para remover o NRECNO que SEMPRE faz parte do indice !
         nCons := 0
         nLenKey := Len(uKey)
         //cPart := "" (unnecessary, cPart is used only inside the loop FOR/NEXT)

         For i := 1 To nLen

            aFld := ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i]

            nThis := ::IndexFieldLen(aFld)
            cPart := SubStr(uKey, nCons + 1, nThis)

            AAdd(::aPosition, aFld[SR_IDXFLD_POS])

            IF Len(aFld) >= SR_IDXFLD_XFORM .AND. aFld[SR_IDXFLD_XFORM] != NIL
               AAdd(::aSeekXF, IdxBlkPad(aFld[SR_IDXFLD_XFORM], nThis))
            ELSE
               AAdd(::aSeekXF, NIL)
            ENDIF

            cType := ::IndexFieldType(aFld)
            // unnecessary, the value is not used
            //lNull := ::aFields[::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i, 2], SR_FIELD_NULLABLE]
            // unnecessary, the value is not used
            //nFDec := ::aFields[::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i, 2], SR_FIELD_DEC]
            // unnecessary, the value is not used
            //nFLen := ::aFields[::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i, 2], SR_FIELD_LEN]

            IF i == 1 .AND. nThis >= Len(uKey)
               IF uKey == ""
                  Exit
               ENDIF
            ELSE
               IF Len(cPart) == 0
                  Exit
               ENDIF
            ENDIF

            // Ajuste abaixo - pgs � tudo NOT NULL, nao deve dar trim se for indice sintetico

            IF ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_SYNTH_INDEX_COL_POS] > 0
               AAdd(::aQuoted, ::Quoted(::ConvType(cPart, cType, @lPartialSeek, nThis), .F., , , , .T.))
            ELSE

               AAdd(::aQuoted, ::Quoted(::ConvType(cPart, cType, @lPartialSeek, nThis), !lSoft, , , , .F.))
            ENDIF
            AAdd(::aDat, ::ConvType(cPart, cType, , nThis))

            nCons += nThis

            IF nLenKey < nCons
               Exit
            ENDIF

         Next i

         cJoin1 := " " + ::cQualifiedTableName + " A "
         cJoin3 := ::GetSelectList()

         IF ::aInfo[SR_AINFO_REVERSE_INDEX] .OR. lLast
            aTemp := ::WherePgsMinor(::aQuoted, lPartialSeek .OR. lSoft)
         ELSE
            aTemp := ::WherePgsMajor(::aQuoted, lPartialSeek .OR. lSoft)
         ENDIF

         cTemp := "SELECT" + Eval(::Optmizer_ns, ::nCurrentFetch) + cJoin3 + "FROM" + cJoin1
         cSql := ""

         IF Len(aTemp) > 0
            For i := 1 To Len(aTemp)
               //cSql += "SELECT * FROM (" + cTemp + " WHERE " + aTemp[i] + ::OrderBy(NIL,.T.) + Eval(::Optmizer_ne, ::nCurrentFetch) + " ) TMP" + AllTrim(Str(i))
               //test fix for seek last
               cSql += "SELECT * FROM (" + cTemp + " WHERE " + aTemp[i] + ::OrderBy(NIL, IIf(lLast, .F., .T.)) + Eval(::Optmizer_ne, ::nCurrentFetch) + " ) TMP" + AllTrim(Str(i))
               IF i != Len(aTemp)
                  cSql += SR_CRLF + "UNION" + SR_CRLF
               ENDIF
            Next i
            //cSql += StrTran(::OrderBy(NIL, .T. ), "A.", "" ) + Eval(::Optmizer_ne, ::nCurrentFetch)
            //test fix for seek last
            IF Len(aTemp) > 1 .AND. ::HasExpressionOrder()
               // PostgreSQL only accepts result column names (not expressions) in
               // the ORDER BY of a UNION, so wrap the UNION in a subselect
               cSql := "SELECT * FROM (" + SR_CRLF + cSql + SR_CRLF + ") TMPALL " + StrTran(::OrderBy(NIL, IIf(lLast, .F., .T.)), "A.", "") + Eval(::Optmizer_ne, ::nCurrentFetch)
            ELSE
               cSql += StrTran(::OrderBy(NIL, IIf(lLast, .F., .T.)), "A.", "") + Eval(::Optmizer_ne, ::nCurrentFetch)
            ENDIF
         ELSE
            //test fix for seek last
            //cSql := "SELECT" + Eval(::Optmizer_ns, ::nCurrentFetch) + cJoin3 + "FROM" + cJoin1 + ::OrderBy(NIL, .T. ) + Eval(::Optmizer_ne, ::nCurrentFetch)
            cSql := "SELECT" + Eval(::Optmizer_ns, ::nCurrentFetch) + cJoin3 + "FROM" + cJoin1 + ::OrderBy(NIL, IIf(lLast, .F., .T.)) + Eval(::Optmizer_ne, ::nCurrentFetch)
         ENDIF

         ::oSql:Execute(cSql + IIf(::oSql:lComments, " /* " + IIf(lSoft, "Soft", "") + "Seek " + Str(::aInfo[SR_AINFO_INDEXORD]) + " */",""))

         Exit

      SR_OTHERWISE

         ::RuntimeErr("26")
         Set(_SET_EXACT, uSet)
         Return NIL

      EndSwitch

      ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NCACHEBEGIN] := 0
      ::aInfo[SR_AINFO_NPOSCACHE] := 0
      ::FirstFetch()

      IF ::lNoData .OR. ::aInfo[SR_AINFO_EOF]
         ::aInfo[SR_AINFO_EOF] := .T.
         ::aInfo[SR_AINFO_FOUND] := .F.
      ELSE

         IF HB_IsChar(uKey) .AND. uKey == ""
            ::aInfo[SR_AINFO_FOUND] := .T.
         ELSE
            For i := 1 To Len(::aQuoted)
               Do Case
               Case Len(::aSeekXF) >= i .AND. ::aSeekXF[i] != NIL .AND. HB_IsChar(::aDat[i])
                  // Expression index component: compare in the transformed domain
                  ::aInfo[SR_AINFO_FOUND] := (Left(Eval(::aSeekXF[i], ::aLocalBuffer[::aPosition[i]]), Len(::aDat[i])) == ::aDat[i])
               Case HB_IsNumeric(::aLocalBuffer[::aPosition[i]]) .AND. HB_IsChar(::aDat[i])
                  ::aInfo[SR_AINFO_FOUND] := (::aLocalBuffer[::aPosition[i]] = Val(::aDat[i]))
               Case HB_IsChar(::aLocalBuffer[::aPosition[i]]) .AND. HB_IsNumeric(::aDat[i])
                  ::aInfo[SR_AINFO_FOUND] := (::aLocalBuffer[::aPosition[i]] = Str(::aDat[i]))
               Case HB_IsDate(::aLocalBuffer[::aPosition[i]]) .AND. HB_IsChar(::aDat[i])
                  ::aInfo[SR_AINFO_FOUND] := (::aLocalBuffer[::aPosition[i]] = SToD(::aDat[i]))
               Case HB_IsDateTime(::aLocalBuffer[::aPosition[i]]) .AND. HB_IsChar(::aDat[i])
                  ::aInfo[SR_AINFO_FOUND] := (::aLocalBuffer[::aPosition[i]] = hb_stot(::aDat[i]))
               Case HB_IsDate(::aLocalBuffer[::aPosition[i]]) .AND. HB_IsDate(::aDat[i]) .AND. ::nPartialDateSeek > 0 .AND. i == Len(::aQuoted)
                  ::aInfo[SR_AINFO_FOUND] := (Left(DToS(::aLocalBuffer[::aPosition[i]]), ::nPartialDateSeek) == Left(DToS(::aDat[i]), ::nPartialDateSeek))
               Case HB_IsDate(::aLocalBuffer[::aPosition[i]]) .AND. HB_IsDate(::aDat[i]) .AND. ::nPartialDateSeek == 0 .AND. i == Len(::aQuoted) .AND. lsoft
                  ::aInfo[SR_AINFO_FOUND] := (DToS(::aLocalBuffer[::aPosition[i]]) >= DToS(::aDat[i]))
               Case HB_IsDateTime(::aLocalBuffer[::aPosition[i]]) .AND. HB_IsDateTime(::aDat[i]) .AND. ::nPartialDateSeek > 0 .AND. i == Len(::aQuoted)
                  ::aInfo[SR_AINFO_FOUND] := (Left(hb_ttos(::aLocalBuffer[::aPosition[i]]), ::nPartialDateSeek) == Left(hb_ttos(::aDat[i]), ::nPartialDateSeek))
               Case HB_IsDateTime(::aLocalBuffer[::aPosition[i]]) .AND. HB_IsDateTime(::aDat[i]) .AND. ::nPartialDateSeek == 0 .AND. i == Len(::aQuoted) .AND. lsoft
                  ::aInfo[SR_AINFO_FOUND] := (hb_ttos(::aLocalBuffer[::aPosition[i]]) >= hb_ttos(::aDat[i]))
               Case ValType(::aLocalBuffer[::aPosition[i]]) != ValType(::aDat[i])
                  ::RuntimeErr("28")
                  Set(_SET_EXACT, uSet)
                  Return NIL
               Otherwise
                  IF HB_IsChar(::aLocalBuffer[::aPosition[i]])
                     ::aInfo[SR_AINFO_FOUND] := (Left(::aLocalBuffer[::aPosition[i]], Len(::aDat[i])) == ::aDat[i])
                  ELSE
                     ::aInfo[SR_AINFO_FOUND] := (::aLocalBuffer[::aPosition[i]] = ::aDat[i])
                  ENDIF
               EndCase

               IF !::aInfo[SR_AINFO_FOUND]
                  Exit
               ENDIF
            Next i
         ENDIF
      ENDIF

      IF ::aInfo[SR_AINFO_FOUND]
         ::aInfo[SR_AINFO_EOF] := .F.
         ::aInfo[SR_AINFO_BOF] := .F.
         ::aInfo[SR_AINFO_RECNO] := ::aLocalBuffer[::hnRecno]
      ELSE
         ::aInfo[SR_AINFO_FOUND] := .F.
         IF lSoft .AND. ::lNoData
            ::GetBuffer(.T.)
            ::aInfo[SR_AINFO_RECNO] := ::aInfo[SR_AINFO_RCOUNT] + 1
            ::aLocalBuffer[::hnRecno] := ::aInfo[SR_AINFO_RECNO]
         ELSEIF lSoft
            ::aInfo[SR_AINFO_EOF] := .F.
            ::aInfo[SR_AINFO_RECNO] := ::aLocalBuffer[::hnRecno]
         ELSE
            ::GetBuffer(.T.)
            ::aInfo[SR_AINFO_RECNO] := ::aInfo[SR_AINFO_RCOUNT] + 1
            ::aLocalBuffer[::hnRecno] := ::aInfo[SR_AINFO_RECNO]
         ENDIF
      ENDIF

      ::oSql:FreeStatement()

   ENDIF

   Set(_SET_EXACT, uSet)

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:ConvType(cData, cType, lPartialSeek, nThis, lLike)

   Local dRet
   Local cD := "19600101"
   Local cD1 := "19600101 000000"

   DEFAULT lLike TO .F.

   Switch cType
   Case "C"
      IF Len(cData) < nThis // .AND. Right(cData, 1) != " "
         lPartialSeek := .T.
      ENDIF
      Exit
   Case "N"
      Return Val(cData)
   Case "D"
      IF Len(cData) < 8 .AND. !Empty(cData)
         ::nPartialDateSeek := Len(cData)
         cData += SubStr(cD, Len(cData) + 1, 8 - Len(cData))
         lPartialSeek := .T.
         lLike := .F.
      ELSE
         lPartialSeek := .F.
         lLike := .F.
      ENDIF
      dRet := SToD(cData)
      Return dRet
   Case "T"
      IF Len(cData) < 15 .AND. !Empty(cData)
         ::nPartialDateSeek := Len(cData)
         cData += SubStr(cD1, Len(cData) + 1, 15 - Len(cData))
         lPartialSeek := .T.
         lLike := .F.
      ELSE
         lPartialSeek := .F.
         lLike := .F.
      ENDIF
      dRet := hb_stot(cData)
      Return dRet
   Case "L"
      Return cData $ "SY.T."
   EndSwitch

Return IIf(lLike .AND. lPartialSeek, RTrim(cData + "%"), cData)

//----------------------------------------------------------------------------//

Static Function IsNull(cPar)

   IF cPar == "NULL" .OR. cPar == "0" .OR. cPar == " "
      Return .T.
   ENDIF

Return .F.

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:SetBOF()

   ::aInfo[SR_AINFO_BOF] := .T.

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:ReadPage(nDirection, lWasDel)

   Local i
   Local cJoin1
   Local cJoin3
   Local cTemp
   Local aTemp
   Local cSql := ""
   Local uRecord
   Local nFecth
   Local nBlockPos := 0
   Local nPos
   Local nOldBg
   Local nOldEnd
   Local lCacheIsEmpty

   HB_SYMBOL_UNUSED(nBlockPos)

   //-------- Paging cache

   IF ::lCollectingBehavior
      For Each i In ::aSelectList
         IF i == 1
            ::lCollectingBehavior := .F.
            Exit
         ENDIF
      Next
   ENDIF

   IF Abs(::aInfo[SR_AINFO_SKIPCOUNT]) >= (::nCurrentFetch)
      IF ::nCurrentFetch <= 16
         ::nCurrentFetch := Max(60, ::nCurrentFetch * ::nCurrentFetch)
      ELSE
         ::nCurrentFetch += Abs(::aInfo[SR_AINFO_SKIPCOUNT]) * 3
      ENDIF
      ::nCurrentFetch := Min(::nCurrentFetch, 500)
   ELSE
      ::lCollectingBehavior := .F.
      ::nCurrentFetch := Max(Abs(::aInfo[SR_AINFO_SKIPCOUNT]), 30)
   ENDIF

   //-------- Paging cache

   cJoin1 := " " + ::cQualifiedTableName + " A "
   cJoin3 := ::GetSelectList()

   IF ::aInfo[SR_AINFO_REVERSE_INDEX]
      aTemp := IIf(nDirection != SR_ORD_DIR_FWD, ::WherePgsMajor(), ::WherePgsMinor())
   ELSE
      aTemp := IIf(nDirection == SR_ORD_DIR_FWD, ::WherePgsMajor(), ::WherePgsMinor())
   ENDIF

   cTemp := "SELECT" + Eval(::Optmizer_ns, ::nCurrentFetch) + cJoin3 + "FROM" + cJoin1

   For i := 1 To Len(aTemp)
      cSql += "SELECT * FROM (" + cTemp + " WHERE " + aTemp[i] + ::OrderBy(NIL, nDirection == SR_ORD_DIR_FWD) + Eval(::Optmizer_ne, ::nCurrentFetch) + " ) TMP" + AllTrim(Str(i))
      IF i != Len(aTemp)
         cSql += SR_CRLF + "UNION" + SR_CRLF
      ENDIF
   Next i

   IF Len(aTemp) > 1 .AND. ::HasExpressionOrder()
      // PostgreSQL only accepts result column names (not expressions) in
      // the ORDER BY of a UNION, so wrap the UNION in a subselect
      cSql := "SELECT * FROM (" + SR_CRLF + cSql + SR_CRLF + ") TMPALL " + StrTran(::OrderBy(NIL, nDirection == SR_ORD_DIR_FWD), "A.", "") + Eval(::Optmizer_ne, ::nCurrentFetch) +;
              IIf(::oSql:lComments, " /* Skip " + IIf(nDirection == SR_ORD_DIR_FWD, "FWD", "BWD") + " */","")
   ELSE
      cSql += StrTran(::OrderBy(NIL, nDirection == SR_ORD_DIR_FWD), "A.", "") + Eval(::Optmizer_ne, ::nCurrentFetch) +;
              IIf(::oSql:lComments, " /* Skip " + IIf(nDirection == SR_ORD_DIR_FWD, "FWD", "BWD") + " */","")
   ENDIF

  ::oSql:Execute(cSql)

   IF !(lWasDel .AND. (!SR_UseDeleteds()))
      IF (::oSql:nRetCode := ::oSql:Fetch(NIL, .F., ::aFields)) != SQL_SUCCESS
         Return NIL
      ENDIF
   ELSE
   ENDIF

   ::oSql:nRetCode := ::oSql:Fetch(, .F., ::aFields)

   Switch ::oSql:nRetCode
   Case SQL_SUCCESS

      nOldBg := ::aInfo[SR_AINFO_NCACHEBEGIN]
      nOldEnd := ::aInfo[SR_AINFO_NCACHEEND]
      lCacheIsEmpty := (nOldBg == nOldEnd) .AND. nOldEnd == 0

      IF nDirection == SR_ORD_DIR_FWD

         nBlockPos := SR_FIXCACHEPOINTER(::aInfo[SR_AINFO_NPOSCACHE] + 1)

         ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NPOSCACHE] + ::nCurrentFetch

         IF nOldBg == nOldEnd
            IF ::aInfo[SR_AINFO_NCACHEEND] > SR_CACHE_PAGE_SIZE * 3   // 3 pages...
               ::aInfo[SR_AINFO_NCACHEEND] -= (SR_CACHE_PAGE_SIZE * 3)
            ENDIF
            ::aInfo[SR_AINFO_EOF_AT] := 0
         ELSEIF nOldBg < nOldEnd
            IF ::aInfo[SR_AINFO_NCACHEEND] > SR_CACHE_PAGE_SIZE * 3   // 3 pages...
               ::aInfo[SR_AINFO_NCACHEEND] -= (SR_CACHE_PAGE_SIZE * 3)
               IF ::aInfo[SR_AINFO_NCACHEEND] >= (::aInfo[SR_AINFO_NCACHEBEGIN] - 2)
                  ::aInfo[SR_AINFO_NCACHEBEGIN] := ::aInfo[SR_AINFO_NCACHEEND] + 2
               ENDIF
               ::aInfo[SR_AINFO_EOF_AT] := 0
               ::aInfo[SR_AINFO_BOF_AT] := 0
            ENDIF
         ELSE
            IF ::aInfo[SR_AINFO_NCACHEEND] >= (::aInfo[SR_AINFO_NCACHEBEGIN] - 2)
               ::aInfo[SR_AINFO_NCACHEBEGIN] := ::aInfo[SR_AINFO_NCACHEEND] + 2
               ::aInfo[SR_AINFO_EOF_AT] := 0
               ::aInfo[SR_AINFO_BOF_AT] := 0
            ENDIF
            IF ::aInfo[SR_AINFO_NCACHEEND] > SR_CACHE_PAGE_SIZE * 3   // 3 pages...
               ::aInfo[SR_AINFO_NCACHEEND] -= (SR_CACHE_PAGE_SIZE * 3)
               ::aInfo[SR_AINFO_EOF_AT] := 0
               ::aInfo[SR_AINFO_BOF_AT] := 0
            ENDIF
            IF ::aInfo[SR_AINFO_NCACHEBEGIN] > SR_CACHE_PAGE_SIZE * 3   // 3 pages...
               ::aInfo[SR_AINFO_NCACHEBEGIN] -= (SR_CACHE_PAGE_SIZE * 3)
               ::aInfo[SR_AINFO_EOF_AT] := 0
               ::aInfo[SR_AINFO_BOF_AT] := 0
            ENDIF

         ENDIF
         IF ::aInfo[SR_AINFO_NCACHEBEGIN] == 0
            ::aInfo[SR_AINFO_NCACHEBEGIN] := 1
         ENDIF
         IF ::aInfo[SR_AINFO_NPOSCACHE] == 0
            ::aInfo[SR_AINFO_NPOSCACHE] := 1
         ENDIF
         IF ::aCache[nBlockPos] == NIL
            ::aCache[nBlockPos] := Array(Len(::aLocalBuffer))
         ENDIF
         ::oSql:GetLine(::aFields, .F., @::aCache[nBlockPos])
         uRecord := ::aCache[nBlockPos, ::hnRecno]
         IF ::aInfo[SR_AINFO_NPOSCACHE] == 0
            ::aInfo[SR_AINFO_NPOSCACHE] := 1
         ENDIF
         nPos := ::aInfo[SR_AINFO_NPOSCACHE] + IIf(lCacheIsEmpty, 0, 1)
         IF nPos > (SR_CACHE_PAGE_SIZE * 3)
            nPos := 1
         ENDIF

      ELSEIF nDirection == SR_ORD_DIR_BWD

         nBlockPos := SR_FIXCACHEPOINTER(::aInfo[SR_AINFO_NPOSCACHE] - 1)

         ::aInfo[SR_AINFO_NCACHEBEGIN] := ::aInfo[SR_AINFO_NPOSCACHE] - ::nCurrentFetch
         IF nOldBg == nOldEnd
            IF ::aInfo[SR_AINFO_NCACHEBEGIN] < 1
               ::aInfo[SR_AINFO_NCACHEBEGIN] += (SR_CACHE_PAGE_SIZE * 3)
            ENDIF
            ::aInfo[SR_AINFO_EOF_AT] := 0

         ELSEIF nOldBg < nOldEnd
            IF ::aInfo[SR_AINFO_NCACHEBEGIN] < 1
               ::aInfo[SR_AINFO_NCACHEBEGIN] += (SR_CACHE_PAGE_SIZE * 3)
               IF ::aInfo[SR_AINFO_NCACHEEND] + 2 >= ::aInfo[SR_AINFO_NCACHEBEGIN]
                  ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NCACHEBEGIN] - 2
               ENDIF
               ::aInfo[SR_AINFO_EOF_AT] := 0
               ::aInfo[SR_AINFO_BOF_AT] := 0
            ENDIF
         ELSE
            IF ::aInfo[SR_AINFO_NCACHEEND] + 2 >= ::aInfo[SR_AINFO_NCACHEBEGIN]
               ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NCACHEBEGIN] - 2
               ::aInfo[SR_AINFO_EOF_AT] := 0
               ::aInfo[SR_AINFO_BOF_AT] := 0
            ENDIF
            IF ::aInfo[SR_AINFO_NCACHEBEGIN] < 1
               ::aInfo[SR_AINFO_NCACHEBEGIN] += (SR_CACHE_PAGE_SIZE * 3)
               ::aInfo[SR_AINFO_EOF_AT] := 0
               ::aInfo[SR_AINFO_BOF_AT] := 0
            ENDIF
            IF ::aInfo[SR_AINFO_NCACHEEND] < 1
               ::aInfo[SR_AINFO_NCACHEEND] += (SR_CACHE_PAGE_SIZE * 3)
               ::aInfo[SR_AINFO_EOF_AT] := 0
               ::aInfo[SR_AINFO_BOF_AT] := 0
            ENDIF
         ENDIF

         IF ::aInfo[SR_AINFO_NCACHEEND] == 0
            ::aInfo[SR_AINFO_NCACHEEND] := (SR_CACHE_PAGE_SIZE * 3)
         ENDIF
         IF ::aInfo[SR_AINFO_NPOSCACHE] == 0
            ::aInfo[SR_AINFO_NPOSCACHE] := (SR_CACHE_PAGE_SIZE * 3)
         ENDIF
         IF ::aCache[nBlockPos] == NIL
            ::aCache[nBlockPos] := Array(Len(::aLocalBuffer))
         ENDIF
         ::oSql:GetLine(::aFields, .F., @::aCache[nBlockPos])
         uRecord := ::aCache[nBlockPos, ::hnRecno]
         nPos := ::aInfo[SR_AINFO_NPOSCACHE] - IIf(lCacheIsEmpty, 0, 1)
         IF nPos < 1
            nPos := (SR_CACHE_PAGE_SIZE * 3)
         ENDIF

      ELSE
         ::aInfo[SR_AINFO_NPOSCACHE] := ::aInfo[SR_AINFO_NCACHEBEGIN] := ::aInfo[SR_AINFO_NCACHEEND] := nBlockPos := 1
         ::oSql:GetLine(::aFields, .F., @::aCache[1])
         uRecord := ::aCache[nBlockPos, ::hnRecno]
      ENDIF

      IF nDirection == SR_ORD_DIR_FWD .OR. nDirection == SR_ORD_DIR_BWD
         For nFecth := 1 To ::nCurrentFetch // TODO: nFecth -> nFetch
            ::oSql:nRetCode := ::oSql:Fetch(NIL, .F., ::aFields)
            IF ::oSql:nRetCode != SQL_SUCCESS
               IF ::oSql:nRetCode == SQL_ERROR
                  DEFAULT ::cLastComm TO ::oSql:cLastComm
                  ::RunTimeErr("999", "[FetchLine Failure][" + AllTrim(Str(::oSql:nRetCode)) + "] " + ::oSql:LastError() + SR_CRLF + SR_CRLF + ;
                     "Last command sent to database : " + SR_CRLF + ::cLastComm)
               ENDIF
               IF nDirection == SR_ORD_DIR_FWD
                  ::aInfo[SR_AINFO_EOF_AT] := uRecord
                  ::aInfo[SR_AINFO_NCACHEEND] := nPos
               ELSE
                  ::aInfo[SR_AINFO_BOF_AT] := uRecord
                  ::aInfo[SR_AINFO_NCACHEBEGIN] := nPos
               ENDIF

               Exit
            ENDIF
            IF nDirection == SR_ORD_DIR_FWD
               nPos ++
               IF nPos > (SR_CACHE_PAGE_SIZE * 3)
                  nPos -= (SR_CACHE_PAGE_SIZE * 3)
               ENDIF
            ELSE
               nPos--
               IF nPos < 1
                  nPos += (SR_CACHE_PAGE_SIZE * 3)
               ENDIF
            ENDIF

            ::oSql:GetLine(::aFields, .F., @::aCache[nPos])
            uRecord := ::aCache[nPos, ::hnRecno]
            IF ::lFetchAll
               AAdd(::aFetch, uRecord)
            ENDIF
         Next nFecth
      ENDIF
      IF ::aCache[::aInfo[SR_AINFO_NPOSCACHE]] != NIL
         ::GetBuffer()     // Loads current cache position to record buffer
      ENDIF
      Exit

   Case SQL_NO_DATA_FOUND

      ::lNoData := .T.

      IF nDirection == SR_ORD_DIR_BWD
         ::aInfo[SR_AINFO_BOF_AT] := ::aInfo[SR_AINFO_RECNO]
      ELSEIF nDirection == SR_ORD_DIR_FWD
         ::aInfo[SR_AINFO_EOF_AT] := ::aInfo[SR_AINFO_RECNO]
         ::GetBuffer(.T.)         // Clean Buffer
      ELSE
         ::GetBuffer(.T.)         // Clean Buffer
      ENDIF

      Exit
   SR_OTHERWISE
      ::lNoData := .T.
      DEFAULT ::cLastComm TO ::oSql:cLastComm
      ::RunTimeErr("999", "[Fetch Failure/First][" + AllTrim(Str(::oSql:nRetCode)) + "] " + ::oSql:LastError() + SR_CRLF + SR_CRLF + ;
         "Last command sent to database : " + SR_CRLF + ::cLastComm)
   EndSwitch

   ::oSql:FreeStatement()

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlRecall()

   Local nRecno := ::aInfo[SR_AINFO_RECNO]

   HB_SYMBOL_UNUSED(nRecno)

   ::sqlGoCold()

   IF ::lCanDel .AND. SR_UseDeleteds()
      IF ::hnDeleted > 0
         IF ::nTCCompat >= 4
            IF (::oSql:Execute(::cUpd + SR_DBQUALIFYM(::cDeletedName) + " = ' ', R_E_C_D_E_L_ = 0 " + ::WhereEqual(), , ::nLogMode)) != SQL_SUCCESS
               ::RuntimeErr("13", SR_Msg(13) + ::oSql:LastError() + SR_CRLF + ;
                  SR_Msg(14) + SR_CRLF + ::oSql:cLastComm)
               Return .F.
            ENDIF
         ELSE
            IF (::oSql:Execute(::cUpd + SR_DBQUALIFYM(::cDeletedName) + " = ' ' " + ::WhereEqual(), , ::nLogMode)) != SQL_SUCCESS
               ::RuntimeErr("13", SR_Msg(13) + ::oSql:LastError() + SR_CRLF + ;
                  SR_Msg(14) + SR_CRLF + ::oSql:cLastComm)
               Return .F.
            ENDIF
         ENDIF

         ::oSql:FreeStatement()
         ::aInfo[SR_AINFO_DELETED] := .F.
         ::aLocalBuffer[::hnDeleted] := " "

         ::aCache[::aInfo[SR_AINFO_NPOSCACHE], ::hnDeleted] := " "
         _SR_ScanExec(Self, {|x|IIf(x:nThisArea != ::nThisArea, ::CheckCache(x), NIL)})
      ENDIF
   ELSE
      SR_MsgLogFile(SR_Msg(12) + ::cFileName)
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlPack()

   Local nRet

   ::sqlGoCold()

   IF ::lCanDel
      IF ::hnDeleted > 0
         IF ::nTCCompat >= 2
            nRet := ::oSql:Execute(::cDel + " WHERE " + SR_DBQUALIFYM(::cDeletedName) + " = '*'", , ::nLogMode)
            IF nRet != SQL_SUCCESS .AND. nRet != SQL_SUCCESS_WITH_INFO .AND. nRet != SQL_NO_DATA_FOUND
               ::RuntimeErr("13", SR_Msg(13) + ::oSql:LastError() + SR_CRLF + ;
                  SR_Msg(14) + SR_CRLF + ::oSql:cLastComm)
               Return .F.
            ENDIF
         ELSE
            nRet := ::oSql:Execute(::cDel + " WHERE " + SR_DBQUALIFYM(::cDeletedName) + " = 'T'", , ::nLogMode)
            IF nRet != SQL_SUCCESS .AND. nRet != SQL_SUCCESS_WITH_INFO .AND. nRet != SQL_NO_DATA_FOUND
               ::RuntimeErr("13", SR_Msg(13) + ::oSql:LastError() + SR_CRLF + ;
                  SR_Msg(14) + SR_CRLF + ::oSql:cLastComm)
               Return .F.
            ENDIF
         ENDIF

         ::oSql:FreeStatement()
         ::Refresh()

      ENDIF
   ELSE
      SR_MsgLogFile(SR_Msg(12) + ::cFileName)
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlDeleteRec()

   Local nRecno := ::aInfo[SR_AINFO_RECNO]

   ::sqlGoCold()

   IF ::lCanDel
      IF !::aInfo[SR_AINFO_DELETED]
         IF ::hnDeleted > 0 .AND. SR_UseDeleteds()
            IF ::nTCCompat >= 2
               IF ::nTCCompat >= 4
                  IF (::oSql:Execute(::cUpd + SR_DBQUALIFYM(::cDeletedName) + " = '*', R_E_C_D_E_L_ = R_E_C_N_O_ " + ::WhereEqual(), , ::nLogMode)) != SQL_SUCCESS
                     ::RuntimeErr("13", SR_Msg(13) + ::oSql:LastError() + SR_CRLF + ;
                        SR_Msg(14) + SR_CRLF + ::oSql:cLastComm)
                     Return .F.
                  ENDIF
               ELSE
                  IF (::oSql:Execute(::cUpd + SR_DBQUALIFYM(::cDeletedName) + " = '*' " + ::WhereEqual(), , ::nLogMode)) != SQL_SUCCESS
                     ::RuntimeErr("13", SR_Msg(13) + ::oSql:LastError() + SR_CRLF + ;
                        SR_Msg(14) + SR_CRLF + ::oSql:cLastComm)
                     Return .F.
                  ENDIF
               ENDIF
            ELSE
               IF (::oSql:Execute(::cUpd + SR_DBQUALIFYM(::cDeletedName) + " = 'T' " + ::WhereEqual(), , ::nLogMode)) != SQL_SUCCESS
                  ::RuntimeErr("13", SR_Msg(13) + ::oSql:LastError() + SR_CRLF + ;
                     SR_Msg(14) + SR_CRLF + ::oSql:cLastComm)
                  Return .F.
               ENDIF
            ENDIF

            ::oSql:FreeStatement()
            ::aInfo[SR_AINFO_DELETED] := .T.
            ::aLocalBuffer[::hnDeleted] := IIf(::nTCCompat > 0, "*", "T")

            IF ::aInfo[SR_AINFO_NPOSCACHE] > 0
               ::aCache[::aInfo[SR_AINFO_NPOSCACHE], ::hnDeleted] :=  ::aLocalBuffer[::hnDeleted]
               _SR_ScanExec(Self, {|x|IIf(x:nThisArea != ::nThisArea, ::CheckCache(x), NIL)})
            ENDIF

         ELSE
            IF (::oSql:Execute(::cDel + ::WhereEqual(), , ::nLogMode)) != SQL_SUCCESS
               ::RuntimeErr("13", SR_Msg(13) + ::oSql:LastError() + SR_CRLF + ;
                  SR_Msg(14) + SR_CRLF + ::oSql:cLastComm)
               Return .F.
            ENDIF

            ::oSql:FreeStatement()

            IF nRecno == ::aInfo[SR_AINFO_EOF_AT]
#if 0
               nPos := ::aInfo[SR_AINFO_NPOSCACHE] - 1
               IF nPos > SR_CACHE_PAGE_SIZE
                  nPos := 1
               ENDIF
               IF (::aInfo[SR_AINFO_NCACHEBEGIN] < ::aInfo[SR_AINFO_NCACHEEND] .AND. (nPos < ::aInfo[SR_AINFO_NCACHEEND] .AND. nPos >= ::aInfo[SR_AINFO_NCACHEBEGIN])) .OR.;
                  (::aInfo[SR_AINFO_NCACHEBEGIN] > ::aInfo[SR_AINFO_NCACHEEND] .AND. (nPos >= ::aInfo[SR_AINFO_NCACHEBEGIN] .OR. nPos < ::aInfo[SR_AINFO_NCACHEEND]))
                  ::aInfo[SR_AINFO_EOF_AT] := ::aCache[nPos, ::hnRecno]
               ENDIF
#endif
               ::aInfo[SR_AINFO_EOF_AT] := 0
            ENDIF

            IF nRecno == ::aInfo[SR_AINFO_BOF_AT]
#if 0
               nPos := ::aInfo[SR_AINFO_NPOSCACHE] + 1
               IF nPos > SR_CACHE_PAGE_SIZE
                  nPos := 1
               ENDIF
               IF (::aInfo[SR_AINFO_NCACHEBEGIN] < ::aInfo[SR_AINFO_NCACHEEND] .AND. (nPos <= ::aInfo[SR_AINFO_NCACHEEND] .AND. nPos > ::aInfo[SR_AINFO_NCACHEBEGIN])) .OR.;
                  (::aInfo[SR_AINFO_NCACHEBEGIN] > ::aInfo[SR_AINFO_NCACHEEND] .AND. (nPos > ::aInfo[SR_AINFO_NCACHEBEGIN] .OR. nPos <= ::aInfo[SR_AINFO_NCACHEEND]))
                  ::aInfo[SR_AINFO_BOF_AT] := ::aCache[nPos, ::hnRecno]
               ENDIF
#endif
               ::aInfo[SR_AINFO_EOF_AT] := 0

            ENDIF

            IF ::hnDeleted > 0
               ::aLocalBuffer[::hnDeleted] := IIf(::nTCCompat > 0, "*", "T")
            ENDIF

            IF ::aInfo[SR_AINFO_NPOSCACHE] != 0
               ::aCache[::aInfo[SR_AINFO_NPOSCACHE]] := NIL
            ENDIF

            ::aInfo[SR_AINFO_DELETED] := .T.

         ENDIF
      ENDIF
   ELSE
      SR_MsgLogFile(SR_Msg(12) + ::cFileName)
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlFlush()
   ::sqlGoCold()
   IF ::lCanICommitNow()
      ::oSql:Commit()
   ENDIF
Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlClose()

   IF ::oSql != NIL
      ::sqlFlush()      // commit when close WA
      IF ::nThisArea > 0
         IF !::lCreating //
            _SR_UnRegister(Self)
         ENDIF
         IF ::lTableLocked
            ::UnlockTable(.T.)
         ENDIF
         IF ::lSharedLock .AND. ::lOpened
            SR_ReleaseLocks(SR_SHARED_TABLE_LOCK_SIGN + Upper(::cFileName), ::oSql)
         ENDIF
      ENDIF
   ENDIF

   IF ++::nOperat > 100 // TODO: mutex ?
      hb_gcAll(.T.)
      ::nOperat := 0
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlCreate(aStruct, cFileName, cAlias, nArea)

   Local i
   Local nConnection
   Local aRet
   Local aRec
   Local aPK
   Local aCreate
   Local cSql
   Local cField
   Local lNotNull
   Local lPrimary
   Local lRet
   Local cTblName
   Local nRet
   Local nRowSize := 0
   Local aMultilang := {}
   Local aField
   Local aCacheInfo := Array(SR_CACHEINFO_LEN)
   Local nPos
   Local cTemp1
   Local cTemp2
   Local cTemp3

   ::cRecnoName := SR_RecnoName()
   ::cDeletedName := SR_DeletedName()

   //AsizeAlloc(::aFetch, 50) // TODO: ASIZEALLOC does nothing in Harbour

   IF ::cWSID == NIL
      ::cWSID := SR_GetUniqueSystemID()
   ENDIF

   aRet := Eval(SR_GetTableInfoBlock(), cFileName)

   ASize(aRet, SR_TABLE_INFO_SIZE)

   IF aRet[SR_TABLE_INFO_CONNECTION] != NIL
      nConnection := aRet[SR_TABLE_INFO_CONNECTION]
   ENDIF

   IF ::nCnt == NIL
      ::nCnt := 1
   ENDIF

   DEFAULT cAlias TO "SQLRDD_SYS_WA_" + StrZero(++::nCnt, 3)

   IF ::nCnt >= 998
      ::nCnt := 1
   ENDIF

   ::nThisArea := nArea
   ::cAlias := cAlias
   ::aInfo[SR_AINFO_SHARED] := .F.
   ::cOriginalFN := Upper(AllTrim(cFileName))
   ::lGoTopOnFirstInteract := SR_GetlGoTopOnFirstInteract()

   IF !::aInfo[SR_AINFO_SHARED]
      ::lQuickAppend := .T.
   ENDIF

   IF SR_GetFastOpen()
      ::aInfo[SR_AINFO_SHARED] := .T.
   ENDIF

   ::cFileName := SR_ParseFileName(aRet[SR_TABLE_INFO_TABLE_NAME])
   ::aFilters := aRet[SR_TABLE_INFO_FILTERS]
   ::cColPK := AllTrim(Upper(aRet[SR_TABLE_INFO_PRIMARY_KEY]))
   ::nRelacType := aRet[SR_TABLE_INFO_RELATION_TYPE]
   ::cOwner := aRet[SR_TABLE_INFO_OWNER_NAME]
   ::cCustomSQL := aRet[SR_TABLE_INFO_CUSTOM_SQL]

   ::lHistoric := aRet[SR_TABLE_INFO_HISTORIC] .OR. SR_SetCreateAsHistoric()

   ::lCanUpd := aRet[SR_TABLE_INFO_CAN_UPDATE]
   ::lCanIns := aRet[SR_TABLE_INFO_CAN_INSERT]
   ::lCanDel := aRet[SR_TABLE_INFO_CAN_DELETE]

   ::lOpened := .T.
   ::lCreating := .T.

   IF aRet[SR_TABLE_INFO_RECNO_NAME] != NIL
      ::cRecnoName := Upper(AllTrim(aRet[SR_TABLE_INFO_RECNO_NAME]))
   ENDIF

   IF aRet[SR_TABLE_INFO_DELETED_NAME] != NIL
      ::cDeletedName := Upper(AllTrim(aRet[SR_TABLE_INFO_DELETED_NAME]))
   ENDIF

   ::oSql := SR_GetConnection(nConnection)

   IF aRet[SR_TABLE_INFO_ALL_IN_CACHE] == NIL
      aRet[SR_TABLE_INFO_ALL_IN_CACHE] := ::oSql:lAllInCache
   ENDIF

   ::lISAM := .T. // !aRet[SR_TABLE_INFO_ALL_IN_CACHE]

   // NewAge compatible rights string...

   ::cRights := "S" + IIf(::lCanUpd, "U", "") + IIf(::lCanIns, "I", "") + IIf(::lCanDel, "D", "") + LTrim(StrZero(::nRelacType, 1))

   IF !Empty(SR_GetGlobalOwner())
      ::cOwner := AllTrim(SR_GetGlobalOwner())
   ELSEIF !Empty(::oSql:cOwner)
      ::cOwner := AllTrim(::oSql:cOwner)
   ENDIF

   IF !Empty(::cOwner) .AND. Right(::cOwner, 1) != "."
      ::cOwner += "."
   ENDIF

   ::cQualifiedTableName := ::cOwner + SR_DBQUALIFYM(::cFileName)

   nPos := hb_HPos(::oSql:aTableInfo, ::cOriginalFN)
   IF nPos > 0
      // REMOVE from cache
      hb_HDelAt(::oSql:aTableInfo, nPos)
   ENDIF

   IF Len(::cFileName) > SR_MAX_TABLE_NAME_LENGHT
      cTblName := subStr(::cFileName, 1, SR_MAX_TABLE_NAME_LENGHT)
      ::cFileName := cTblName
   ELSE
      cTblName := ::cFileName
   ENDIF

   ::lCanSel := .T.

   ::cDel := "DELETE FROM " + ::cQualifiedTableName + " "
   ::cUpd := "UPDATE " + ::cQualifiedTableName + " SET "

   // Release any pending transaction before a DML command

   ::oSql:Commit()
   ::oSql:nTransacCount := 0

   // Drop the table

   ::oSql:Exec("DROP TABLE " + ::cOwner + SR_DBQUALIFYM(cTblName) + " CASCADE" + IIf(::oSql:lComments, " /* create table */", ""), .F.)
   ::oSql:Commit()

   // Catalogs cleanup
   cTemp1 := SR_GetToolsOwner() // calls SR_GetToolsOwner only once
   cTemp2 := "'" + Upper(::cFileName) + "'" // calls Upper only once
   cTemp3 := IIf(::oSql:lComments, " /* Wipe table info */", "") // create the string only once
   ::oSql:Exec("DELETE FROM " + cTemp1 + "SR_MGMNTINDEXES WHERE TABLE_ = " + cTemp2 + IIf(::oSql:lComments, " /* Wipe index info */", ""), .F.)
   ::oSql:Commit()
   ::oSql:Exec("DELETE FROM " + cTemp1 + "SR_MGMNTTABLES WHERE TABLE_ = " + cTemp2 + cTemp3, .F.)
   ::oSql:Commit()
   ::oSql:Exec("DELETE FROM " + cTemp1 + "SR_MGMNTLANG WHERE TABLE_ = " + cTemp2 + cTemp3, .F.)
   ::oSql:Commit()
   ::oSql:Exec("DELETE FROM " + cTemp1 + "SR_MGMNTCONSTRAINTS WHERE TABLE_ = " + cTemp2 + cTemp3, .F.)
   ::oSql:Commit()
   ::oSql:Exec("DELETE FROM " + cTemp1 + "SR_MGMNTCONSTRAINTS WHERE SOURCETABLE_ = " + cTemp2 + cTemp3, .F.)
   ::oSql:Commit()
   ::oSql:Exec("DELETE FROM " + cTemp1 + "SR_MGMNTCONSTRTGTCOLS WHERE SOURCETABLE_ = " + cTemp2 + cTemp3, .F.)
   ::oSql:Commit()
   ::oSql:Exec("DELETE FROM " + cTemp1 + "SR_MGMNTCONSTRSRCCOLS WHERE SOURCETABLE_ = " + cTemp2 + cTemp3, .F.)
   ::oSql:Commit()

   cTemp1 := ::cOwner + SR_DBQUALIFYM(cTblName) // create the string only once
   IF ::oSql:Exec("SELECT * FROM " + cTemp1 + IIf(::oSql:lComments, " /* check dropped table */", ""), .F.) == SQL_SUCCESS
      ::oSql:Commit()
      ::oSql:Exec("DROP TABLE " + cTemp1 + IIf(::oSql:nSystemID == SQLRDD_RDBMS_ORACLE, " CASCADE CONSTRAINTS", "") + IIf(::oSql:lComments, " /* create table */", ""), .T.)
      ::oSql:Commit()
      IF ::oSql:Exec("SELECT * FROM " + cTemp1 + IIf(::oSql:lComments, " /* check dropped table */", ""), .F.) == SQL_SUCCESS
         SR_MsgLogFile("Could not drop existing table " + cTblName + " in dbCreate()")
         ::lOpened := .F.
         Return Self
      ENDIF
   ENDIF
   ::oSql:Commit()

   // If Postgres, create SEQUENCE per table

   ::oSql:Commit()
   ::oSql:Exec("DROP SEQUENCE " + ::cOwner + LimitLen(::cFileName, 3) + "_SQ", .F.)
   ::oSql:Commit()
   ::oSql:Exec("CREATE SEQUENCE " + ::cOwner + LimitLen(::cFileName, 3) + "_SQ START 1")
   ::oSql:Commit()

   // Create the new table

   aPK := {}
   aCreate := {}

   For Each aRec In aStruct

      ASize(aRec, SR_FIELD_INFO_SIZE)

      aRec[SR_FIELD_NAME] := AllTrim(Upper(aRec[SR_FIELD_NAME]))
      aRec[SR_FIELD_TYPE] := AllTrim(Upper(aRec[SR_FIELD_TYPE]))

      IF aRec[SR_FIELD_NULLABLE] == NIL .OR. !HB_IsLogical(aRec[SR_FIELD_NULLABLE])
         aRec[SR_FIELD_NULLABLE] := .T.
      ENDIF
      IF aRec[SR_FIELD_UNIQUE] == NIL
         aRec[SR_FIELD_UNIQUE] := .F.
      ENDIF
      IF aRec[SR_FIELD_PRIMARY_KEY] == NIL
         aRec[SR_FIELD_PRIMARY_KEY] := 0
      ENDIF
      IF aRec[SR_FIELD_MULTILANG] == NIL
         aRec[SR_FIELD_MULTILANG] := MULTILANG_FIELD_OFF
      ENDIF

      IF !("*" + aRec[SR_FIELD_NAME] + "*") $ "*" + ::cRecnoName + "*" //DT__HIST*"
         IF aRec[SR_FIELD_PRIMARY_KEY] != 0
            AAdd(aPk, {aRec[SR_FIELD_PRIMARY_KEY], aRec[SR_FIELD_NAME]})
         ENDIF
         AAdd(aCreate, aRec)
      ENDIF

   Next

   AAdd(aCreate, {::cRecnoName, "N", 15, 0, .F., , MULTILANG_FIELD_OFF, , , 0, .F.})

   IF SR_UseDeleteds()
      AAdd(aCreate, {::cDeletedName, "C", 1, 0, .F., , MULTILANG_FIELD_OFF, , , 0, .F.})
   ENDIF



   IF ::lHistoric
      AAdd(aCreate, {"DT__HIST", "D", 8, 0, .T., , MULTILANG_FIELD_OFF, , , 0, .F.})
   ENDIF

   cSql := "CREATE TABLE " + ::cOwner + SR_DBQUALIFYM(cTblName) + " ( "

   For i := 1 To Len(aCreate)

      cField := Upper(AllTrim(aCreate[i, SR_FIELD_NAME]))
      lPrimary := aCreate[i, SR_FIELD_PRIMARY_KEY] > 0
      nRowSize += aCreate[i, SR_FIELD_LEN]

      IF aCreate[i, SR_FIELD_MULTILANG] .AND. aCreate[i, SR_FIELD_TYPE] $ "MC" .AND. SR_SetMultiLang()
         AAdd(aMultilang, AClone(aCreate[i]))
         aCreate[i, SR_FIELD_TYPE] := "M"
      ENDIF

      cSql += "   " + SR_DBQUALIFYM(cField)
      cSql += " "

      lNotNull := (!aCreate[i, SR_FIELD_NULLABLE]) .OR. lPrimary

      Switch aCreate[i, SR_FIELD_TYPE]

      Case "C"
         IF aCreate[i, SR_FIELD_LEN] > s_nMininumVarchar2Size - 1 // 10
            cSql += "VARCHAR (" + LTrim(Str(aCreate[i, SR_FIELD_LEN], 9, 0)) + ") " + IIf(lNotNull, " NOT NULL", "")
         ELSE
            cSql += "CHAR (" + LTrim(Str(aCreate[i, SR_FIELD_LEN], 9, 0)) + ") " + IIf(lNotNull, " NOT NULL", "")
         ENDIF
         IF cField == ::cDeletedName
            cSql += " default ' '"
         ENDIF
         Exit

      Case "D"
         cSql += "DATE"
         Exit

      Case "L"
         cSql += "BOOLEAN"
         Exit

      Case "M"
         IF aCreate[i, SR_FIELD_LEN] == 4
            cSql += "XML"
         ELSE
            cSql += "TEXT"
         ENDIF
         Exit

      Case "N"
         IF cField == ::cRecnoName
            cSql += "NUMERIC (" + LTrim(Str(aCreate[i, SR_FIELD_LEN], 9, 0)) + "," + LTrim(Str(aCreate[i, SR_FIELD_DEC], 9, 0)) + ") default (nextval('" + ::cOwner + LimitLen(::cFileName, 3) + "_SQ')) NOT NULL UNIQUE"
         ELSE
            cSql += "NUMERIC (" + LTrim(Str(aCreate[i, SR_FIELD_LEN], 9, 0)) + "," + LTrim(Str(aCreate[i, SR_FIELD_DEC])) + ")  default 0 " + IIf(lNotNull, " NOT NULL ", "")
         ENDIF
         Exit

      // postgresql datetime
      Case "T"
         IF aCreate[i, SR_FIELD_LEN] == 4
            cSql += "time  without time zone "
         ELSE
            cSql += "timestamp  without time zone "
         ENDIF
         Exit

      SR_OTHERWISE
         SR_MsgLogFile(SR_Msg(9) + cField + " (" + aCreate[i, SR_FIELD_TYPE] + ")")

      EndSwitch

      cSql += IIf(i != Len(aCreate), ", " + SR_CRLF, SR_CRLF)

   Next i

   cSql += " )"

   ::oSql:Commit()
   nRet := ::oSql:Exec(cSql, .T.)
   lRet := nRet == SQL_SUCCESS .OR. nRet == SQL_SUCCESS_WITH_INFO
   ::oSql:Commit()

   // TODO: review code below
   IF lRet .AND. ::oSql:nSystemID == SQLRDD_RDBMS_MSSQL7 .OR. ::oSql:nSystemID == SQLRDD_RDBMS_POSTGR .OR. ::oSql:nSystemID == SQLRDD_RDBMS_ADABAS .OR. ::oSql:nSystemID == SQLRDD_RDBMS_AZURE // Create SR_RECNO INDEX
   // Culik 18/10/2010 se o server suporta clustered index, adicionamos o mesmo na criacao
      cSql := "CREATE " + IIf(::oSql:lClustered, " CLUSTERED " , " ") + "INDEX " + LimitLen(::cFileName, 3) + "_SR ON " + ::cOwner + SR_DBQUALIFYM(cTblName) + "(" + SR_DBQUALIFYM(::cRecnoName) + ") " + IIf(::oSql:lComments, " /* Unique Index */", "")
      lRet := ::oSql:Exec(cSql, .T.) == SQL_SUCCESS
      ::oSql:Commit()
   ENDIF

   IF lRet .AND. Len(aPk) > 0     // Creates the primary key

      ASort(aPk, , , {|x, y|x[1] < y[1]})
      cSql := ""

      cSql := "ALTER TABLE " + ::cOwner + SR_DBQUALIFYM(cTblName) + " ADD CONSTRAINT " + cTblName + "_PK PRIMARY KEY ("
      For i := 1 To Len(aPk)
         cSql += IIf(i == 1, "", ", ")
         cSql += aPk[i, 2]
      Next i
      cSql += ")"

      IF Len(cSql) > 0
         lRet := ::oSql:Exec(cSql, .T.) == SQL_SUCCESS
         HB_SYMBOL_UNUSED(lRet)
         ::oSql:Commit()
      ENDIF
   ENDIF

   // Add multilang columns in catalog

   For Each aField In aMultilang
      ::oSql:Exec("INSERT INTO " + SR_GetToolsOwner() + "SR_MGMNTLANG ( TABLE_ , COLUMN_, TYPE_, LEN_, DEC_ ) VALUES ( '" + Upper(::cFileName) + "','" + aField[SR_FIELD_NAME] + "', '" + aField[SR_FIELD_TYPE] + "','" + AllTrim(Str(aField[SR_FIELD_LEN], 8)) + "','" + AllTrim(Str(aField[SR_FIELD_DEC], 8)) + "' )")
      ::oSql:Commit()
   Next

   // Update SQLRDD catalogs

   ::oSql:Exec("DELETE FROM " + SR_GetToolsOwner() + "SR_MGMNTTABLES WHERE TABLE_ = '" + Upper(::cFileName) + "'" , .F.)
   ::oSql:Commit()

   ::oSql:Exec("INSERT INTO " + SR_GetToolsOwner() + "SR_MGMNTTABLES ( TABLE_ , SIGNATURE_, CREATED_, TYPE_, REGINFO_ ) VALUES ( '" + Upper(::cFileName) + "','" + HB_SR__MGMNT_VERSION + "', '" + DToS(Date()) + Time() + "','TABLE',' ' )")
   ::oSql:Commit()

   IF Len(aMultilang) > 0
      SR_ReloadMLHash(::oSql)
   ENDIF

   IF ::LineCount(.F.) == -1
      ::lOpened := .F.
      ::RuntimeErr("27", SR_Msg(27) , 2, EG_OPEN, ESQLRDD_OPEN)
      Return Self
   ENDIF

   ::IniFields(.T., , @aCacheInfo)

//   aFill(::aCache, Array(Len(::aLocalBuffer)))
   AEval(::aCache, {|x, i|HB_SYMBOL_UNUSED(x), ::aCache[i] := array(Len(::aLocalBuffer))})

   ::GetBuffer(.T.)         // Clean Buffer
   ::aInfo[SR_AINFO_BOF] := .T.

   ::nCurrentFetch := ::nFetchSize
   ::aInfo[SR_AINFO_SKIPCOUNT] := 0
   ::cLastMove := "OPEN"
   ::Optmizer_1e := "" // TODO: unnecessary
   ::Optmizer_1s := ""
   ::Optmizer_ne := {||""} // TODO: unnecessary
   ::Optmizer_ns := {||""}

   ::Optmizer_1e := " LIMIT 1"
   ::Optmizer_ne := {|x|" LIMIT " + Str(x + 2, 5)}

   ::aInfo[SR_AINFO_HNRECNO] := ::hnRecno
   ::aInfo[SR_AINFO_HNDELETED] := ::hnDeleted

   ASize(::aIndexMgmnt, 0)
   IF SR_CheckMgmntInd()
      ::LoadRegisteredTags()
   ENDIF

   IF !SR_GetFastOpen()

      IF !::LockTable(.F.)
         ::lOpened := .F.
      ENDIF

      ::lSharedLock := .T. // EXCLUSIVE open have EXC and SHARED locks.

      IF ::lOpened
         _SR_Register(Self)
      ENDIF
   ELSE
      _SR_Register(Self)
   ENDIF

   aRet[SR_TABLE_INFO_HISTORIC] := ::lHistoric

   aCacheInfo[SR_CACHEINFO_TABINFO] := aRet
   aCacheInfo[SR_CACHEINFO_TABNAME] := ::cFileName
   aCacheInfo[SR_CACHEINFO_CONNECT] := ::oSql
   aCacheInfo[SR_CACHEINFO_INDEX] := ::aIndexMgmnt
   ::oSql:aTableInfo[::cOriginalFN] := aCacheInfo

Return Self

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlOpenArea(cFileName, nArea, lShared, lReadOnly, cAlias, nDBConnection)

   Local i
   Local nConnection
   Local aRet
   Local nMax := 0
   Local nPos := 0
   Local aCacheInfo
   Local nAllocated
   Local n
   Local lRecnoAdded := .F.

   IF ::cWSID == NIL
      ::cWSID := SR_GetUniqueSystemID()
   ENDIF

   //AsizeAlloc(::aFetch, 50) // TODO: ASIZEALLOC does nothing in Harbour

   ::nThisArea := nArea
   ::cAlias := cAlias
   ::aInfo[SR_AINFO_SHARED] := lShared
   ::cOriginalFN := Upper(AllTrim(cFileName))
   ::lGoTopOnFirstInteract := SR_GetlGoTopOnFirstInteract()

   ::cRecnoName := SR_RecnoName()
   ::cDeletedName := SR_DeletedName()
   ::nFetchSize := SR_FetchSize()

   IF !::aInfo[SR_AINFO_SHARED]
      ::lQuickAppend := .T.
   ENDIF

   IF SR_GetFastOpen()
      ::aInfo[SR_AINFO_SHARED] := .T.
   ENDIF

   IF nDBConnection == 0
      nDBConnection := NIL
   ENDIF

   ::oSql := SR_GetConnection(nDBConnection)

   IF ::oSql:cNextQuery != NIL .OR. (Upper(Left(cFileName, 6)) == "SELECT" .AND. SubStr(cFileName, 7, 1) $ " " + Chr(9) + SR_CRLF)
      IF ::oSql:cNextQuery != NIL
         ::cFileName := ::oSql:cNextQuery
      ELSE
         ::cFileName := cFileName
      ENDIF
      aRet := Array(SR_TABLE_INFO_SIZE)
      aRet[SR_TABLE_INFO_RELATION_TYPE] := SR_TABLE_INFO_RELATION_TYPE_SELECT
      aRet[SR_TABLE_INFO_ALL_IN_CACHE] := .T.
      aRet[SR_TABLE_INFO_CUSTOM_SQL] := ::cFileName
      aRet[SR_TABLE_INFO_HISTORIC] := .F.
      aRet[SR_TABLE_INFO_OWNER_NAME] := ""
      aRet[SR_TABLE_INFO_CAN_UPDATE] := .F.
      aRet[SR_TABLE_INFO_CAN_INSERT] := .F.
      aRet[SR_TABLE_INFO_CAN_DELETE] := .F.
      aRet[SR_TABLE_INFO_PRIMARY_KEY] := ""
      ::oSql:cNextQuery := NIL                     // Reset Next query
   ELSE
      nPos := hb_HPos(::oSql:aTableInfo, ::cOriginalFN)
      IF nPos > 0
#ifdef __XHARBOUR__
         aCacheInfo := AClone(HGETVALUEAT(::oSql:aTableInfo, nPos))
#else
         aCacheInfo := AClone(hb_HValueAt(::oSql:aTableInfo, nPos))
#endif
         aRet := aCacheInfo[SR_CACHEINFO_TABINFO]
         ::cFileName := aCacheInfo[SR_CACHEINFO_TABNAME]
         ::oSql := aCacheInfo[SR_CACHEINFO_CONNECT]
      ELSE
         aCacheInfo := Array(SR_CACHEINFO_LEN)
         aRet := Eval(SR_GetTableInfoBlock(), cFileName)
         ::cFileName := SR_ParseFileName(aRet[SR_TABLE_INFO_TABLE_NAME])
      ENDIF

      IF Len(::cFileName) > SR_MAX_TABLE_NAME_LENGHT
         ::cFileName := subStr(::cFileName, 1, SR_MAX_TABLE_NAME_LENGHT)
      ENDIF

   ENDIF

   ASize(aRet, SR_TABLE_INFO_SIZE)
   IF aRet[SR_TABLE_INFO_CONNECTION] != NIL
      nConnection := aRet[SR_TABLE_INFO_CONNECTION]
      ::oSql := SR_GetConnection(nConnection)
   ENDIF

   IF aRet[SR_TABLE_INFO_NO_TRANSAC] != NIL .AND. aRet[SR_TABLE_INFO_NO_TRANSAC]
      ::oSql := ::oSql:oSqlTransact
   ENDIF

   IF aRet[SR_TABLE_INFO_ALL_IN_CACHE] == NIL
      aRet[SR_TABLE_INFO_ALL_IN_CACHE] := ::oSql:lAllInCache
   ENDIF

   ::aFilters := aRet[SR_TABLE_INFO_FILTERS]

   ::cColPK := AllTrim(Upper(aRet[SR_TABLE_INFO_PRIMARY_KEY]))
   ::nRelacType := aRet[SR_TABLE_INFO_RELATION_TYPE]
   ::cOwner := aRet[SR_TABLE_INFO_OWNER_NAME]
   ::lISAM := .T. // !aRet[SR_TABLE_INFO_ALL_IN_CACHE]
   ::cCustomSQL := aRet[SR_TABLE_INFO_CUSTOM_SQL]

   ::lHistoric := aRet[SR_TABLE_INFO_HISTORIC]

   IF lReadOnly .OR. (!Empty(::cCustomSQL))
      ::lCanUpd := .F.
      ::lCanIns := .F.
      ::lCanDel := .F.
   ELSE
      ::lCanUpd := aRet[SR_TABLE_INFO_CAN_UPDATE]
      ::lCanIns := aRet[SR_TABLE_INFO_CAN_INSERT]
      ::lCanDel := aRet[SR_TABLE_INFO_CAN_DELETE]
   ENDIF

   // NewAge compatible rights string...

   ::cRights := "S" + IIf(::lCanUpd, "U", "") + IIf(::lCanIns, "I", "") + IIf(::lCanDel, "D", "") + LTrim(StrZero(::nRelacType, 1))

   IF aRet[SR_TABLE_INFO_RECNO_NAME] != NIL
     ::cRecnoName := aRet[SR_TABLE_INFO_RECNO_NAME]
   ENDIF

   IF aRet[SR_TABLE_INFO_DELETED_NAME] != NIL
      ::cDeletedName := aRet[SR_TABLE_INFO_DELETED_NAME]
   ENDIF

   IF !Empty(::cCustomSQL)      // Custom SQL Commands requires ALL_DATA_IN_CACHE workarea
      ::lISAM := .F.
   ENDIF

   IF !Empty(SR_GetGlobalOwner())
      ::cOwner := AllTrim(SR_GetGlobalOwner())
   ELSEIF !Empty(::oSql:cOwner)
      ::cOwner := AllTrim(::oSql:cOwner)
   ENDIF

   IF !Empty(::cOwner) .AND. Right(::cOwner, 1) != "."
      ::cOwner := AllTrim(::cOwner) + "."
   ENDIF

   ::lCanSel := .T.
   IF Upper(SubStr(::cFileName, 1, 6)) == "SELECT"
      ::lTableIsSelect := .T.
   ENDIF
   ::cQualifiedTableName := ::cOwner + SR_DBQUALIFYM(::cFileName)

   ::cDel := "DELETE FROM " + ::cQualifiedTableName + " "
   ::cUpd := "UPDATE " + ::cQualifiedTableName + " SET "

   // Search the registered indexes and creates KEY codeblock

   IF Empty(::cCustomSQL)
      IF nPos > 0
         ::aIndexMgmnt := aCacheInfo[SR_CACHEINFO_INDEX]
         ::aFields := aCacheInfo[SR_CACHEINFO_AFIELDS]
         ::aNames := aCacheInfo[SR_CACHEINFO_ANAMES]
         ::aNamesLower := aCacheInfo[SR_CACHEINFO_ANAMES_LOWER]
         ::hnRecno := aCacheInfo[SR_CACHEINFO_HNRECNO]
         ::hnDeleted := aCacheInfo[SR_CACHEINFO_HNDELETED]
         ::aIniFields := aCacheInfo[SR_CACHEINFO_INIFIELDS]
         ::nPosDtHist := aCacheInfo[SR_CACHEINFO_HNPOSDTHIST]
         ::nPosColPK := aCacheInfo[SR_CACHEINFO_HNCOLPK]
         ::nFields := Len(::aFields)
         ::aInfo[SR_AINFO_FCOUNT] := ::nFields
         IF ::hnRecno != NIL
            ::cRecnoName := ::aFields[::hnRecno, SR_FIELD_NAME]
         ENDIF
         IF ::hnDeleted > 0
            ::cDeletedName := ::aFields[::hnDeleted, SR_FIELD_NAME]
         ENDIF
         ASize(::aEmptyBuffer, ::nFields)
         AEval(::aEmptyBuffer, {|x, i|HB_SYMBOL_UNUSED(x), ::aEmptyBuffer[i] := aCacheInfo[SR_CACHEINFO_ABLANK][i]})
         ASize(::aSelectList, ::nFields)
//         aFill(::aCache, Array(Len(::aLocalBuffer)))
         AEval(::aCache, {|x, i|HB_SYMBOL_UNUSED(x), ::aCache[i] := Array(Len(::aLocalBuffer))})
      ELSE
         ASize(::aIndexMgmnt, 0)
      ENDIF
      ::cFltUsr := ::SolveSQLFilters("A")
   ELSE
      ::cFltUsr := ""
      ASize(::aIndexMgmnt, 0)
   ENDIF

   IF !::lISAM    // load the result set to memory
      ::lGoTopOnFirstInteract := .T.
      ::IniFields(.T., .T., @aCacheInfo)

      IF ::aFields == NIL
         ::lOpened := .F.
         ::RuntimeErr("32", SR_Msg(32) , 2, EG_OPEN, ESQLRDD_OPEN)
         Return Self
      ENDIF

      // Load the cache to ::aCache

      ASize(::aCache, SR_ARRAY_BLOCK2)
      nAllocated := SR_ARRAY_BLOCK2
      n := 0

      IF ::hnRecno == NIL .OR. ::hnRecno == 0
         ::hnRecno := ::nFields + 1
         ::nFields ++
         ::lCanUpd := .F.
         ::lCanIns := .F.
         ::lCanDel := .F.
         lRecnoAdded := .T.
         AAdd(::aNames, ::cRecnoName)
         AAdd(::aFields, {::cRecnoName, "N", 15, 0})
         AAdd(::aEmptyBuffer, 0)
      ENDIF

      Do While (::oSql:Fetch(, .F., ::aFields)) == SQL_SUCCESS
         n ++
         IF n > nAllocated
            Switch nAllocated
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

            ASize(::aCache, nAllocated)
         ENDIF

         ::aCache[n] := Array(::nFields)

         For i := 1 To ::nFields
            IF lRecnoAdded .AND. i == ::nFields
               ::aCache[n, i] := n
               nMax := n
            ELSE
               ::aCache[n, i] := ::oSql:FieldGet(i, ::aFields, .F.)
            ENDIF
            IF !lRecnoAdded .AND. i == ::hnRecno
               nMax := Max(nMax, ::aCache[n, i])
            ENDIF
         Next i
      EndDo

      ASize(::aCache, n)
      ::nLastRec := nMax
      ::aInfo[SR_AINFO_RCOUNT] := nMax
      ::aInfo[SR_AINFO_FCOUNT] := ::nFields
      ::aInfo[SR_AINFO_FOUND] := .F.
      ::aInfo[SR_AINFO_NPOSCACHE] := 1

      ::Default()

      ::oSql:FreeStatement()

   ELSE

      IF nPos < 1
         ::IniFields(.T., , @aCacheInfo)
      ENDIF

      IF ::aFields == NIL
         ::lOpened := .F.
         ::RuntimeErr("32", SR_Msg(32) + ": " + ::cFileName , 2, EG_OPEN, ESQLRDD_OPEN)
         Return Self
      ENDIF

      IF ::LineCount(.F.) == -1
         ::lOpened := .F.
         ::RuntimeErr("27", SR_Msg(27) , 2, EG_OPEN, ESQLRDD_OPEN)
         Return Self
      ENDIF

      IF Empty(::cCustomSQL) .AND. nPos <= 0
         IF SR_CheckMgmntInd()
            ::LoadRegisteredTags()
         ENDIF
      ENDIF

      AEval(::aCache, {|x, i|HB_SYMBOL_UNUSED(x), ::aCache[i] := Array(Len(::aLocalBuffer))})

      ::GetBuffer(.T.)         // Clean Buffer
      ::aInfo[SR_AINFO_BOF] := .T.

      ::nCurrentFetch := ::nFetchSize
      ::aInfo[SR_AINFO_SKIPCOUNT] := 0
      ::cLastMove := "OPEN"
      ::Optmizer_1e := ""
      ::Optmizer_1s := ""
      ::Optmizer_ne := {||""}
      ::Optmizer_ns := {||""}

      ::Optmizer_1e := " LIMIT 1"
      ::Optmizer_ne := {|x|" LIMIT " + Str(x + 2, 5)}
   ENDIF

   ::aInfo[SR_AINFO_HNRECNO] := ::hnRecno
   ::aInfo[SR_AINFO_HNDELETED] := ::hnDeleted

   ::nLogMode := ::oSql:nLogMode

   IF !SR_GetFastOpen()

      IF !lShared
         IF !::LockTable(.F.)
            ::lOpened := .F.
         ENDIF
         ::lSharedLock := .T. // EXCLUSIVE open have EXC and SHARED locks.
      ELSE
        IF !::LockTable(.T.)   // Test If can Lock the file for a moment in current ID
            ::lOpened := .F.
         ELSE
            ::lSharedLock := SR_SetLocks(SR_SHARED_TABLE_LOCK_SIGN + Upper(::cFileName), ::oSql)
         ENDIF
      ENDIF

      IF ::lOpened
         _SR_Register(Self)
      ENDIF
   ELSE
      _SR_Register(Self)
   ENDIF

   IF nPos <= 0 .AND. Empty(::cCustomSQL)
      aCacheInfo[SR_CACHEINFO_TABINFO] := aRet
      aCacheInfo[SR_CACHEINFO_TABNAME] := ::cFileName
      aCacheInfo[SR_CACHEINFO_CONNECT] := ::oSql
      aCacheInfo[SR_CACHEINFO_INDEX] := ::aIndexMgmnt
      ::oSql:aTableInfo[::cOriginalFN] := aCacheInfo
   ENDIF

   IF aRet[SR_TABLE_INFO_ALL_IN_CACHE]
      ::lGoTopOnFirstInteract := .T.
   ENDIF

Return Self

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:CreateOrclFunctions(cOwner, cFileName)

   Local lRet
   Local cTblName
   Local cSql

   IF Len(cFileName) > SR_MAX_TABLE_NAME_LENGHT
      cTblName := subStr(cFileName, 1, SR_MAX_TABLE_NAME_LENGHT)
      cFileName := cTblName
   ELSE
      cTblName := cFileName
   ENDIF

   ::oSql:Exec("CREATE OR REPLACE FUNCTION " + cOwner + LimitLen(cFileName, 3) + "_SP RETURN NUMBER AS ID_R NUMBER; BEGIN SELECT " + cOwner + LimitLen(cFileName, 3) + "_SQ.NEXTVAL INTO ID_R FROM DUAL; RETURN ID_R; END;")

   cSql := "CREATE OR REPLACE TRIGGER " + cOwner + LimitLen(cFileName, 3) + "_SR BEFORE INSERT ON " +;
           cOwner + SR_DBQUALIFYM(cTblName) + " FOR EACH ROW DECLARE v_seq " +;
           SR_DBQUALIFYM(cTblName) + "." + ::cRecnoName + "%TYPE; BEGIN If :OLD." +;
           ::cRecnoName + " IS NULL THEN SELECT " + cOwner + LimitLen(cFileName, 3) + "_SQ.NEXTVAL INTO v_seq FROM DUAL; :NEW." +;
           ::cRecnoName + " := v_seq; END IF; END;"
   lRet := ::oSql:Exec(cSql, .T.) == SQL_SUCCESS
   ::oSql:Commit()

Return lRet

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlZap()

   Local nRet

   ::sqlGoCold()

   IF ::lCanDel

      nRet := ::oSql:execute(::cDel  + IIf(::oSql:lComments, " /* Zap */", ""), .F., ::nLogMode)

      ::oSql:FreeStatement()

      IF nRet != SQL_SUCCESS .AND. nRet != SQL_SUCCESS_WITH_INFO .AND. nRet != SQL_NO_DATA_FOUND
         Return .F.
      ENDIF

      IF ::oSql:lUseSequences .AND. ::lUseSequences
         ::oSql:Commit()
         ::oSql:Exec("select setval('" +::cOwner + LimitLen(::cFileName, 3) + "_SQ'  , 1)")
         ::oSql:Commit()
      ENDIF

      ::sqlFlush()

      ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NCACHEBEGIN] := 0
      ::aInfo[SR_AINFO_NPOSCACHE] := 0
      ::aInfo[SR_AINFO_EOF_AT] := 0
      ::aInfo[SR_AINFO_BOF_AT] := 0
      ::aInfo[SR_AINFO_EOF] := .T.
      ::aInfo[SR_AINFO_BOF] := .T.
   ELSE
      SR_MsgLogFile(SR_Msg(12) + ::cFileName)
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlOrderListAdd(cBagName, cTag)

   Local i
   Local c
   Local cWord := ""
   Local aCols := {}
   Local cList := ""
   Local cOrdName
   Local nPos
   Local nInd
   Local aInd := {}
   Local nLen
   Local cXBase := ""
   Local cCol
   Local nPosAt
   Local cSqlA
   Local cSqlD
   Local aRet
   Local lSyntheticVirtual := .F.
   Local cPhysicalVIndexName
   Local cVInd
   Local uComp

   HB_SYMBOL_UNUSED(cList)

   IF !Empty(cVInd := SR_GetSVIndex())
      lSyntheticVirtual := .F.
      cPhysicalVIndexName := SubStr(cVInd, 1, 3) + SubStr(::cFileName, 1, 25)
   ELSEIF Len(cBagName) > 0 .AND. SubStr(cBagName, 4, 1) == "@"
      lSyntheticVirtual := .F.
      cPhysicalVIndexName := SubStr(cBagName, 1, 3) + SubStr(::cFileName, 1, 25)
      cBagName := SubStr(cBagName, 5)
   ELSE
      aRet := Eval(SR_GetIndexInfoBlock(), cBagName)
      ASize(aRet, SR_TABLE_INFO_SIZE)
      cBagName := SR_ParseFileName(aRet[SR_TABLE_INFO_TABLE_NAME])

      IF cTag == NIL .OR. Empty(AllTrim(cTag))

         // Check If the index is already open

         nInd := AScan(::aIndex, {|x|AllTrim(Upper(x[10])) == AllTrim(Upper(cBagName))})

         IF nInd > 0 .AND. DUPL_IND_DETECT
            // Index already opened
            Return nInd
         ENDIF

         // Not opened, than try find it in the orders management

         nInd := AScan(::aIndexMgmnt, {|x|AllTrim(Upper(x[SR_INDEXMAN_IDXNAME])) == AllTrim(Upper(cBagName))})
         IF nInd > 0
            AAdd(aInd, nInd)
            nInd ++
            Do While nInd <= Len(::aIndexMgmnt)
               IF AllTrim(Upper(::aIndexMgmnt[nInd, SR_INDEXMAN_IDXNAME])) == AllTrim(Upper(cBagName))
                  AAdd(aInd, nInd)
               ELSE
                  Exit
               ENDIF
               nInd ++
            EndDo
         ENDIF
         cTag := NIL
      ELSE
         nInd := AScan(::aIndexMgmnt, {|x|AllTrim(Upper(x[SR_INDEXMAN_IDXNAME])) == AllTrim(Upper(cBagName)) .AND. AllTrim(Upper(x[SR_INDEXMAN_TAG])) == AllTrim(Upper(cTag))})
         IF nInd > 0
            // Index already opened
            AAdd(aInd, nInd)
         ENDIF
      ENDIF
   ENDIF

   // Check if BagName is a list of fields or a real index name

   cCol := ""

   IF Len(aInd) == 0
      For i := 1 To Len(cBagName)
         c := SubStr(cBagName, i, 1)
         IF IsDigit(c) .OR. IsAlpha(c) .OR. c == "_" .OR. c == " "
            cWord += c
         ENDIF
         IF c $ "|-;+-/*" .AND. !Empty(cWord)
            AAdd(aCols, Upper(cWord))
            cCol += IIf(Len(cCol) != 0, ",", "") + Upper(cWord)
            cWord := ""
         ENDIF
      Next i
      IF Len(cWord) > 0
         AAdd(aCols, Upper(cWord))
         cCol += IIf(Len(cCol) != 0, ",", "") + Upper(cWord)
      ENDIF

      IF ::lHistoric
         AAdd(aCols, "DT__HIST")
         cCol += IIf(Len(cCol) != 0, ",", "") + "DT__HIST"
      ENDIF

      AAdd(aCols, ::cRecnoName)
      cCol += IIf(Len(cCol) != 0, ",", "") + ::cRecnoName

      AAdd(::aIndexMgmnt, {"", "", "Direct", aCols, "", "", "", "", &("{|| " + AllTrim(cBagName) + " }"), , IIf(lSyntheticVirtual, cPhysicalVIndexName, NIL)})

//      IF Empty(::cCustomSQL)
//         aInf := ::oSql:aTableInfo[::cOriginalFN]
//         aInf[SR_CACHEINFO_INDEX] := ::aIndexMgmnt
//      ENDIF

      AAdd(aInd, Len(::aIndexMgmnt))

   ENDIF

   For Each nInd In aInd

      IF !Empty(::aIndexMgmnt[nInd, SR_INDEXMAN_COLUMNS])
         aCols := {"INDKEY_" + AllTrim(::aIndexMgmnt[nInd, SR_INDEXMAN_COLUMNS])}
      ELSE
         IF HB_IsChar(::aIndexMgmnt[nInd, SR_INDEXMAN_IDXKEY])
            aCols := &("{" + ::aIndexMgmnt[nInd, SR_INDEXMAN_IDXKEY] + "}")
         ELSE
            aCols := ::aIndexMgmnt[nInd, SR_INDEXMAN_IDXKEY]
         ENDIF
      ENDIF
      cOrdName := ::aIndexMgmnt[nInd, SR_INDEXMAN_TAG]

      IF Empty(cOrdName)
         cOrdName := ""
      ENDIF

      IF ::aIndexMgmnt[nInd, SR_INDEXMAN_VIRTUAL_SYNTH] != NIL
         lSyntheticVirtual := .T.
         cPhysicalVIndexName := ::aIndexMgmnt[nInd, SR_INDEXMAN_VIRTUAL_SYNTH]
      ELSE
         cPhysicalVIndexName := NIL
      ENDIF

      cSqlA := " ORDER BY "
      cSqlD := " ORDER BY "

      cXBase := ""

      AAdd(::aIndex, {"", "", {}, "", "", "", NIL, NIL, cOrdName, cBagName, , , , , , 0, SubStr(::aIndexMgmnt[nInd, SR_INDEXMAN_SIGNATURE], 19, 1) == "D", cPhysicalVIndexName, , , ::aIndexMgmnt[nInd, SR_INDEXMAN_IDXNAME]})
      nLen := Len(::aIndex)

      For i := 1 To Len(aCols)

         IF HB_IsChar(aCols[i]) .AND. "(" $ aCols[i]

            // Expression index component (UPPER/SUBSTR/LEFT/STRZERO/...)

            IF !::CanOpenExpressionIndex()
               ::RunTimeErr("18", SR_Msg(18) + aCols[i] + " Table : " + ::cFileName + ;
                  " (index uses a PostgreSQL expression key;" + ;
                  " it can only be opened on a PostgreSQL connection)")
               Return 0    // error exit
            ENDIF

            uComp := ::BuildIndexComponent(aCols[i])

            IF HB_IsArray(uComp)
               IF ::osql:lPostgresql8
                  cSqlA += " " + uComp[SR_IDXFLD_SQL] + " NULLS FIRST,"
                  cSqlD += " " + uComp[SR_IDXFLD_SQL] + " DESC NULLS LAST,"
               ELSE
                  cSqlA += " " + uComp[SR_IDXFLD_SQL] + ","
                  cSqlD += " " + uComp[SR_IDXFLD_SQL] + " DESC,"
               ENDIF
               cXBase += uComp[SR_IDXFLD_NAME] + " + "
               AAdd(::aIndex[nLen, SR_AINDEX_INDEX_FIELDS], uComp)
               Loop
            ELSEIF HB_IsChar(uComp)
               aCols[i] := uComp       // STR()/DTOS() map to the plain column
            ELSE
               ::RunTimeErr("18", SR_Msg(18) + aCols[i] + " Table : " + ::cFileName)
               Return 0    // error exit
            ENDIF

         ENDIF

         nPosAt := At(aCols[i], " ")

         IF nPosAt == 0
            cCol := aCols[i]
         ELSE
            cCol := SubStr(aCols[i], 1, nPosAt)
         ENDIF

         IF ::osql:lPostgresql8
            cSqlA += " A." + SR_DBQUALIFYM(cCol) + " NULLS FIRST,"
            cSqlD += " A." + SR_DBQUALIFYM(cCol) + " DESC NULLS LAST,"
         ELSE
            cSqlA += " A." + SR_DBQUALIFYM(cCol) + ","
            cSqlD += " A." + SR_DBQUALIFYM(cCol) + " DESC,"
         ENDIF

         IF (nPos := AScan(::aNames, {|x|x == cCol})) != 0
            IF ::aNames[nPos] != ::cRecnoName
               ::aIndex[nLen, SR_AINDEX_SYNTH_INDEX_COL_POS] := nPos
               Switch ::aFields[nPos, SR_FIELD_TYPE]
               Case "C"
                  IF ::aNames[nPos] == ::cDeletedName
                     cXBase += "Deleted() + "
                  ELSE
                     cXBase += ::aNames[nPos] + " + "
                  ENDIF
                  Exit
               Case "D"
                  cXBase += "DTOS(" + ::aNames[nPos] + ") + "
                  Exit
               Case "T"
                  cXBase += "TTOS(" + ::aNames[nPos] + ") + " // TODO: TTOS -> HB_TTOS
                  Exit
               Case "N"
                  cXBase += "STR(" + ::aNames[nPos] + ", " + AllTrim(Str(::aFields[nPos, SR_FIELD_LEN])) + ", " + AllTrim(Str(::aFields[nPos, SR_FIELD_DEC])) + ") + "
                  Exit
               Case "L"
                  cXBase += "Sr_cdbvalue(" + ::aNames[nPos] + ")" + " + "
               EndSwitch
            ENDIF
         ELSE
            ::RunTimeErr("18", SR_Msg(18) + cCol + " Table : " + ::cFileName)
            Return 0       // error exit
         ENDIF

         AAdd(::aIndex[nLen, SR_AINDEX_INDEX_FIELDS], {aCols[i], nPos})

      Next i

      cXBase := Left(cXBase, Len(cXBase) - 2)

      cSqlA := Left(cSqlA, Len(cSqlA) - 1) + " "
      cSqlD := Left(cSqlD, Len(cSqlD) - 1) + " "

      ::aIndex[nLen, SR_AINDEX_ORDER_ASCEND] := cSqlA
      ::aIndex[nLen, SR_AINDEX_ORDER_DESEND] := cSqlD
      ::aIndex[nLen, SR_AINDEX_INDEX_KEY] := RTrim(IIf(nInd > 0 .AND. (!Empty(::aIndexMgmnt[nInd, SR_INDEXMAN_COLUMNS])), ::aIndexMgmnt[nInd, SR_INDEXMAN_IDXKEY], cXBase))
      IF !Empty(::aIndexMgmnt[nInd, SR_INDEXMAN_COLUMNS])
         IF RDDNAME() == "SQLEX"
            // SQLEX does not expose the INDKEY_ column as a field, so the key
            // codeblock must evaluate the original xBase expression client
            // side (same value stored in INDKEY_, without the recno suffix)
            ::aIndex[nLen, SR_AINDEX_INDEX_KEY_CODEBLOCK] := &("{|| SR_Val2Char(" + AllTrim(::aIndexMgmnt[nInd, SR_INDEXMAN_IDXKEY]) + ") }")
         ELSE
            ::aIndex[nLen, SR_AINDEX_INDEX_KEY_CODEBLOCK] := AScan(::aNames, "INDKEY_" + AllTrim(::aIndexMgmnt[nInd, SR_INDEXMAN_COLUMNS]))
         ENDIF
      ELSE
         ::aIndex[nLen, SR_AINDEX_INDEX_KEY_CODEBLOCK] := &("{|| " + cXBase + " }")
      ENDIF

      IF SubStr(::aIndexMgmnt[nInd, SR_INDEXMAN_FOR_EXPRESS], 1, 1) != "#"
         ::aIndex[nLen, SR_AINDEX_FOR_CLAUSE] := RTrim(::aIndexMgmnt[nInd, SR_INDEXMAN_FOR_EXPRESS])
      ELSE
         ::aIndex[nLen, SR_AINDEX_FOR_CLAUSE] := "INDFOR_" + SubStr(::aIndexMgmnt[nInd, SR_INDEXMAN_FOR_EXPRESS], 2, 3) + " = 'T'"
      ENDIF

      ::aIndex[nLen, SR_AINDEX_STR_DESCENDS] := ""
      ::aIndex[nLen, SR_AINDEX_SYNTH_INDEX_COL_POS] := IIf(nInd > 0 .AND. (!Empty(::aIndexMgmnt[nInd, SR_INDEXMAN_COLUMNS])), ::aIndex[nLen, SR_AINDEX_SYNTH_INDEX_COL_POS], 0)

      IF lSyntheticVirtual
         ::aIndex[nLen, SR_AINDEX_VIRTUAL_INDEX_EXPR] := ::GetSyntheticVirtualExpr(aCols, "A")
      ENDIF

   Next

   ::lStable := .F.
   ::lOrderValid := .T.

   IF ::aInfo[SR_AINFO_INDEXORD] == 0
      IF cTag == NIL
         ::aInfo[SR_AINFO_INDEXORD] := 1
         ::aInfo[SR_AINFO_REVERSE_INDEX] := ::aIndex[1, SR_AINDEX_DESCEND_INDEX_ORDER]
      ELSE
         ::aInfo[SR_AINFO_INDEXORD] := Len(::aIndex)
         ::aInfo[SR_AINFO_REVERSE_INDEX] := ::aIndex[Len(::aIndex), SR_AINDEX_DESCEND_INDEX_ORDER]
      ENDIF
   ENDIF

Return ::aInfo[SR_AINFO_INDEXORD] // Len(::aIndex) Controlling order should not be changed.

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlOrderCreate(cIndexName, cColumns, cTag, cConstraintName, cTargetTable, aTargetColumns, lEnable)

   Local i
   Local c
   Local cWord := ""
   Local aCols := {}
   Local cNextTagNum
   Local cFor
   Local cForDb := ""
   Local cColFor
   Local aConstraintCols := {}
   Local cList := ""
   Local cList2 := ""
   Local cListConstraint := ""
   Local cListConstraint_Source := ""
   Local lHaveTag
   Local nNewTag
   Local lTagFound
   Local cPhisicalName
   Local cSql
   Local lRet
   Local lSyntheticIndex := .F.
   Local lInFunction := .F.
   Local cColIndx
   Local bIndexKey
   Local bIndexFor
   Local lInParams := .F.
   Local aInf
   Local nLenTag
   Local nOldOrd
   Local aRet
   Local lDesc := .F.
   Local lSyntheticVirtual := .F.
   Local cPhysicalVIndexName
   Local cPrevPhysicalVIndexName
   Local cVInd
   Local aOldPhisNames := {}
   Local cName
   Local aExprCols
   Local nKeySize := 0

   HB_SYMBOL_UNUSED(nKeySize)

   HB_SYMBOL_UNUSED(lEnable)

   IF HB_IsArray(aTargetColumns) .AND. Len(aTargetColumns) > 0 .AND. HB_IsArray(aTargetColumns[1])
      aTargetColumns := aTargetColumns[1]
   ENDIF

   lHaveTag := !Empty(cTag)

   // Release any pending transaction before a DDL command

   ::sqlGoCold()

   IF ::oSql:nTransacCount >  0
      ::oSql:Commit()
      ::oSql:nTransacCount := 0
   ENDIF

   IF cConstraintName == NIL
      cConstraintName := ""
   ENDIF

   IF !Empty(cVInd := SR_GetSVIndex())
      lSyntheticVirtual := .F.
      cPhysicalVIndexName := SubStr(cVInd, 1, 3) + SubStr(::cFileName, 1, 25)
   ELSEIF Len(cColumns) > 4 .AND. SubStr(cColumns, 4, 1) == "@"
      lSyntheticVirtual := .F.
      cPhysicalVIndexName := SubStr(cColumns, 1, 3) + SubStr(::cFileName, 1, 25)
      cColumns := SubStr(cColumns, 5)
   ENDIF

   IF !SR_GetSyntheticIndex()
      For i := 1 To Len(cColumns)
         c := SubStr(cColumns, i, 1)
         IF lInFunction .OR. lInParams
            IF c == ")"
               lInFunction := .F.
               lInParams := .F.
               IF !Empty(cWord)
                  AAdd(aCols, Upper(cWord))
                  cWord := ""
               ENDIF
            ELSEIF c $ "," .AND. !Empty(cWord)
               AAdd(aCols, Upper(cWord))
               cWord := ""
               lInParams := .T.
            ELSEIF c $ ","
               lInParams := .T.
            ELSEIF c $ "("       // dtos(otherfunc()) not allowed
               lSyntheticIndex := .T.
               Exit
            ELSEIF c == "-" .AND. SubStr(cColumns, i + 1, 1) == ">"
               IF SR_GetlAllowRelationsInIndx()
                  lSyntheticIndex := .T.
                  Exit
               ENDIF
               i ++
               cWord := ""
            ELSEIF IsAlpha(c) .OR. c == "_" .OR. (IsDigit(c) .AND. (IsAlpha(Left(cWord, 1)) .OR. Left(cWord, 1) == "_"))
               cWord += c
            ENDIF
         ELSE
            IF IsDigit(c) .OR. IsAlpha(c) .OR. c == "_"
               cWord += c
            ENDIF
            IF c == "("
               IF Upper(cWord) == "STR"
                  cWord := ""
                  lInFunction := .T.
               ELSEIF Upper(cWord) == "DTOS"
                  cWord := ""
                  lInFunction := .T.
               ELSEIF Upper(cWord) == "DELETED" .AND. ::hnDeleted > 0
                  AAdd(aCols, ::cDeletedName)
                  cWord := ""
               ELSEIF Upper(cWord) == "RECNO"
                  cWord := ""
                  lInFunction := .T.
               ELSE
                  lSyntheticIndex := .T.
                  lSyntheticVirtual := .F.
                  Exit
               ENDIF
            ELSE
               IF c $ "|-;+-/*" .AND. !Empty(cWord)
                  IF c == "-" .AND. SubStr(cColumns, i + 1, 1) == ">"
                     IF SR_GetlAllowRelationsInIndx()
                        lSyntheticIndex := .T.
                        Exit
                     ENDIF
                     i ++
                  ELSE
                     AAdd(aCols, Upper(cWord))
                  ENDIF
                  cWord := ""
               ENDIF
            ENDIF
         ENDIF
      Next i
   ELSE
      lSyntheticIndex := .T.
      lSyntheticVirtual := .F.
   ENDIF

   IF !lSyntheticIndex
      IF Len(cWord) > 0
         AAdd(aCols, Upper(cWord))
      ENDIF
   ENDIF

   // Second chance: keys using translatable Harbour functions (UPPER, SUBSTR,
   // LEFT, STRZERO, ...) become native PostgreSQL expression indexes instead
   // of a synthetic INDKEY_ column. Only untranslatable (user defined)
   // functions still fall back to the synthetic column.

   IF lSyntheticIndex .AND. !SR_GetSyntheticIndex() .AND. ::CanUseExpressionIndex()
      aExprCols := ::ParseIndexComponents(cColumns)
      IF aExprCols != NIL
         lSyntheticIndex := .F.
         aCols := aExprCols
      ENDIF
   ENDIF

   IF !Empty(AllTrim(cConstraintName))
      aConstraintCols := {}
      AEval(aCols, {|x|AAdd(aConstraintCols, IIf(HB_IsArray(x), ::aNames[x[SR_IDXFLD_POS]], x))})
   ENDIF

   IF !lSyntheticIndex

      IF ::lHistoric
         AAdd(aCols, "DT__HIST")
      ENDIF

      IF ((!::lHistoric .AND. Len(aCols) == 1) .OR. (::lHistoric .AND. Len(aCols) == 2))
         IF HB_IsArray(aCols[1]) .OR. AllTrim(aCols[1]) != ::cRecnoName   //minor hack for indexes with only recno (or history) column....
            AAdd(aCols, ::cRecnoName)
         ENDIF
      ELSE
         AAdd(aCols, ::cRecnoName)
      ENDIF
   ENDIF

   IF !lSyntheticIndex .AND. Len(aCols) > SR_GetSyntheticIndexMinimun()
      // Legacy rule: keys with many columns used to become synthetic. When
      // expression indexes are enabled PostgreSQL handles multi column and
      // expression indexes natively, so keep the regular index instead of
      // creating an INDKEY_ column.
      IF !::CanUseExpressionIndex()
         lSyntheticIndex := .T.
         lSyntheticVirtual := .F.
      ENDIF
   ENDIF

   aRet := Eval(SR_GetIndexInfoBlock(), cIndexName)
   ASize(aRet, SR_TABLE_INFO_SIZE)

   cIndexName := SR_ParseFileName(aRet[SR_TABLE_INFO_TABLE_NAME])

   IF Empty(cIndexName)
      cIndexName := ::cFileName
   ENDIF

   IF Empty(cTag) .AND. (!Empty(cIndexName)) .AND. (!lSyntheticIndex)
      cTag := cIndexName
   ENDIF

   // Removes from the control structures

   ASize(::aIndexMgmnt, 0)
   ::oSql:Exec("SELECT TABLE_,SIGNATURE_,IDXNAME_,IDXKEY_,IDXFOR_,IDXCOL_,TAG_,TAGNUM_,PHIS_NAME_ FROM " + SR_GetToolsOwner() + "SR_MGMNTINDEXES  WHERE TABLE_ = '" + Upper(::cFileName) + "' AND IDXNAME_ = '" + Upper(AllTrim(cIndexName)) + "'" + IIf(lHaveTag, " AND TAG_ = '" + cTag + "'", "") + " ORDER BY IDXNAME_, TAGNUM_", .T., .T., @::aIndexMgmnt)

   For i := 1 To Len(::aIndexMgmnt)
      AAdd(aOldPhisNames, AllTrim(::aIndexMgmnt[i, 9]))
      IF !Empty(::aIndexMgmnt[i, SR_INDEXMAN_COLUMNS])
         ::DropColumn("INDKEY_" + AllTrim(::aIndexMgmnt[i, SR_INDEXMAN_COLUMNS]), .F.)
      ENDIF
      IF SubStr(::aIndexMgmnt[i, SR_INDEXMAN_FOR_EXPRESS], 1, 1) == "#"
         ::DropColumn("INDFOR_" + SubStr(::aIndexMgmnt[i, SR_INDEXMAN_FOR_EXPRESS], 2, 3), .F., .T.)
      ENDIF
      IF Len(::aIndexMgmnt[i, SR_INDEXMAN_IDXKEY]) > 4 .AND. SubStr(::aIndexMgmnt[i, SR_INDEXMAN_IDXKEY], 4, 1) == "@"
         cPrevPhysicalVIndexName := SubStr(::aIndexMgmnt[i, SR_INDEXMAN_IDXKEY], 1, 3) + SubStr(::cFileName, 1, 25)
         HB_SYMBOL_UNUSED(cPrevPhysicalVIndexName)
      ENDIF
   Next i

   IF HB_IsArray(::aLastOrdCond) .AND. Len(::aLastOrdCond) > 1
      IF ::aLastOrdCond[1] != NIL
         // Try to create an easy xBase => SQL translation
         cFor := ::ParseForClause(::aLastOrdCond[1])

         // Try FOR clause in SQL
         IF ::oSql:Exec("SELECT A.* FROM " + ::cQualifiedTableName + " A WHERE 0 = 1 AND (" + cFor + ")", .F.) == SQL_SUCCESS
            cForDb := cFor
         ELSE
            i := 1
            Do While AScan(::aNames, {|x|Upper(x) == "INDFOR_" + StrZero(i, 3)}) > 0
               i++
            EndDo
            cForDB := "#" + StrZero(i, 3) + ::aLastOrdCond[1]
            cColFor := "INDFOR_" + StrZero(i, 3)
            bIndexFor := &("{|| " + AllTrim(::aLastOrdCond[1]) + " }")
            ::AlterColumns({{cColFor, "C", 1, 0, , SQL_CHAR}}, .F.)
            ::Refresh()
         ENDIF
      ENDIF

      IF ::aLastOrdCond[7] != NIL
         lDesc := ::aLastOrdCond[7]
      ENDIF
   ENDIF

   ::oSql:Exec("DELETE FROM " + SR_GetToolsOwner() + "SR_MGMNTINDEXES WHERE TABLE_ = '" + Upper(::cFileName) + "' AND IDXNAME_ = '" + Upper(AllTrim(cIndexName)) + "'" + IIf(lHaveTag, " AND TAG_ = '" + cTag + "'", "") + IIf(::oSql:lComments, " /* Wipe index info 01 */", ""), .F.)
   ::oSql:Commit()

   ASize(::aIndexMgmnt, 0)
   ::oSql:Exec("SELECT TABLE_,SIGNATURE_,IDXNAME_,IDXKEY_,IDXFOR_,IDXCOL_,TAG_,TAGNUM_ FROM " + SR_GetToolsOwner() + "SR_MGMNTINDEXES WHERE TABLE_ = '" + Upper(::cFileName) + "' ORDER BY IDXNAME_, TAGNUM_", .F., .T., @::aIndexMgmnt)
   ::oSql:Commit()

   cNextTagNum := StrZero(Val(IIf(Len(::aIndexMgmnt) == 0, "0", ::aIndexMgmnt[Len(::aIndexMgmnt), SR_INDEXMAN_TAGNUM])) + 1, 6)

   // Create the index

   ::oSql:Commit()      // All Locks should be released to INDEX a table

   nLenTag := Len(IIf(lHaveTag, "_" + cTag, "_" + cNextTagNum))
   cPhisicalName := cIndexName + IIf(lHaveTag, "_" + cTag, "_" + cNextTagNum)

   IF Len(cIndexName) + nLenTag > 30
      cPhisicalName := Left(cIndexName, 30 - nLenTag) + IIf(lHaveTag, "_" + cTag, "_" + cNextTagNum)
   ENDIF
   IF SubStr(cPhisicalName, 1, 1) == "_"
      cPhisicalName := "I" + SubStr(cPhisicalName, 2) // cPhisicalName[1] := "I"
   ENDIF

   IF lSyntheticIndex

      lTagFound := .F.
      HB_SYMBOL_UNUSED(lTagFound)

      IF Len(cColumns) > 4 .AND. SubStr(cColumns, 4, 1) == "@"
         cColumns := SubStr(cColumns, 5)
      ENDIF

      // look for an empty tag column

      For nNewTag := 1 To 120
         lTagFound := .T.
         For i := 1 To Len(::aIndexMgmnt)
            IF SubStr(::aIndexMgmnt[i, SR_INDEXMAN_COLUMNS], 1, 3) == StrZero(nNewTag, 3)
               lTagFound := .F.
               Exit
            ENDIF
         Next i
         IF lTagFound .OR. Len(::aIndexMgmnt) == 0
            Exit
         ENDIF
      Next nNewTag

      cColIndx := "INDKEY_" + StrZero(nNewTag, 3)

      aCols := {cColIndx}

      bIndexKey := &("{|| " + AllTrim(cColumns) + " }")

      // Update all records with the index key

      nOldOrd := (::cAlias)->(IndexOrd())

      (::cAlias)->(DBSetOrder(0))
      (::cAlias)->(DBGoTop())

      nKeySize := Len(SR_Val2Char(Eval(bIndexKey))) +15

      // Create the index column in the table and add it to aCols
      ::AlterColumns({{cColIndx, "C", Min(nKeysize, 254), 0, , SQL_CHAR}}, .F., .F.)

      ::Refresh()
//       bIndexKey := &("{|| " + AllTrim(cColumns) + " }")
//
//       // Update all records with the index key
//
//       nOldOrd := (::cAlias)->(IndexOrd())
//
//       (::cAlias)->(DBSetOrder(0))
//       (::cAlias)->(DBGoTop())

      IF cColFor == NIL
         Do While !(::cAlias)->(Eof())
            ::oSql:Exec(::cUpd + cColIndx + " = E'" + SR_ESCAPESTRING(SR_Val2Char(Eval(bIndexKey)) + Str(RecNo(), 15), ::oSql:nSystemID) + "' WHERE " + SR_DBQUALIFYM(::cRecnoName) + " = " + Str((::cAlias)->(RecNo())))
            (::cAlias)->(dbSkip())
         EndDo
      ELSE
         Do While !(::cAlias)->(Eof())
            ::oSql:Exec(::cUpd + cColIndx + " = E'" + SR_ESCAPESTRING(SR_Val2Char(Eval(bIndexKey)) + Str(RecNo(), 15), ::oSql:nSystemID) + "' WHERE " + SR_DBQUALIFYM(::cRecnoName) + " = " + Str((::cAlias)->(RecNo())))
            ::oSql:Exec(::cUpd + cColFor  + " = '" + IIf(Eval(bIndexFor), "T", "F") + "' WHERE " + SR_DBQUALIFYM(::cRecnoName) + " = " + Str((::cAlias)->(RecNo())))
            (::cAlias)->(dbSkip())
         EndDo
         IF Len(aCols) < 9    // If index has 9 or more columns... no sense to optimize!
            AAdd(aCols, cColFor)
         ENDIF
      ENDIF

      ::oSql:Commit()
      (::cAlias)->(DBSetOrder(nOldOrd))

      IF ::lHistoric
         IF Len(aCols) < 9    // If index has 9 or more columns... no sense to optimize!
            AAdd(aCols, "DT__HIST")
         ENDIF
      ENDIF

      IF ::osql:lPostgresql8
         // PGS 8.3 will use it once released
         For i := 1 To Len(aCols)
            cList += SR_DBQUALIFYM(aCols[i]) + " NULLS FIRST"
            cList += IIf(i == Len(aCols), "", ",")
            cList2 += Chr(34) + aCols[i] + Chr(34)
            cList2 += IIf(i == Len(aCols), "", ",")
         Next i
      ELSE
         For i := 1 To Len(aCols)
            cList += SR_DBQUALIFYM(aCols[i])
            cList += IIf(i == Len(aCols), "", ",")
            cList2 += Chr(34) + aCols[i] + Chr(34)
            cList2 += IIf(i == Len(aCols), "", ",")
         Next i
      ENDIF

      // Drop the index

      IF AScan(aOldPhisNames, cPhisicalName) == 0
         AAdd(aOldPhisNames, cPhisicalName)
      ENDIF

      For Each cName In aOldPhisNames
         ::oSql:Exec("DROP INDEX " + cName + IIf(::oSql:lComments, " /* Create Index */", ""), .F.)
      Next
      cSql := "CREATE INDEX " + cPhisicalName + " ON " + ::cQualifiedTableName + " (" + cList + ")"
      ::oSql:Commit()
      cSql +=  + IIf(::oSql:lComments, " /* Create synthetic Index */", "")
      lRet := ::oSql:Exec(cSql, .T.) == SQL_SUCCESS .OR. ::oSql:nRetCode == SQL_SUCCESS_WITH_INFO

      IF lRet
         ::oSql:Commit()
         cSql := "INSERT INTO " + SR_GetToolsOwner() + "SR_MGMNTINDEXES (TABLE_,SIGNATURE_,IDXNAME_,PHIS_NAME_,IDXKEY_,IDXFOR_,IDXCOL_,TAG_,TAGNUM_) VALUES ( '" + Upper(::cFileName) + "','" + DToS(Date()) + " " + Time() + IIf(lDesc, " D", " A") + "','"
         cSql += Upper(AllTrim(cIndexName)) + "','" + cPhisicalName + "','" + SR_ESCAPESTRING(cColumns, ::oSql:nSystemID) + "','" + SR_ESCAPESTRING(cForDB, ::oSql:nSystemID) + "','" + StrZero(nNewTag, 3) + "','" + cTag + "','" + cNextTagNum + "' )"
         ::oSql:Exec(cSql, .T.)
      ENDIF

   ELSE     // Not a Synthetic Index

      IF cColFor != NIL
         nOldOrd := (::cAlias)->(IndexOrd())
         (::cAlias)->(DBSetOrder(0))
         (::cAlias)->(DBGoTop())
         Do While !(::cAlias)->(Eof())
            ::oSql:Exec(::cUpd + cColFor + " = '" + IIf(Eval(bIndexFor), "T", "F") + "' WHERE " + SR_DBQUALIFYM(::cRecnoName) + " = " + Str((::cAlias)->(RecNo())))
            (::cAlias)->(DBSkip())
         EndDo
         ::oSql:Commit()
         (::cAlias)->(DBSetOrder(nOldOrd))
      ENDIF

      // xBase semantics: key columns must not hold NULL, or column based
      // navigation cannot reach those rows. Normalized before the index is
      // built, so the btree is created once over the corrected data.

      ::EnsureKeyColumnsNotNull(aCols)

      IF ::osql:lPostgresql8
         // PGS 8.3 will use it once released
         For i := 1 To Len(aCols)
            IF HB_IsArray(aCols[i])
               // Expression index component: index the SQL expression itself
               cList += "(" + StrTran(aCols[i][SR_IDXFLD_SQL], "A.", "") + ") NULLS FIRST"
               cList2 += Chr(34) + aCols[i][SR_IDXFLD_NAME] + Chr(34)
            ELSE
               cList += SR_DBQUALIFYM(aCols[i]) + " NULLS FIRST"
               cList2 += Chr(34) + aCols[i] + Chr(34)
            ENDIF
            cList += IIf(i == Len(aCols), "", ",")
            cList2 += IIf(i == Len(aCols), "", ",")
         Next i
      ELSE
         For i := 1 To Len(aCols)
            IF HB_IsArray(aCols[i])
               cList += "(" + StrTran(aCols[i][SR_IDXFLD_SQL], "A.", "") + ")"
               cList2 += Chr(34) + aCols[i][SR_IDXFLD_NAME] + Chr(34)
            ELSE
               cList += SR_DBQUALIFYM(aCols[i])
               cList2 += Chr(34) + aCols[i] + Chr(34)
            ENDIF
            cList += IIf(i == Len(aCols), "", ",")
            cList2 += IIf(i == Len(aCols), "", ",")
         Next i
      ENDIF

      // Drop the index

      IF AScan(aOldPhisNames, cPhisicalName) == 0
         AAdd(aOldPhisNames, cPhisicalName)
      ENDIF

      For Each cName In aOldPhisNames
         ::oSql:Exec("DROP INDEX " + cName + IIf(::oSql:lComments, " /* Create Index */", ""), .F.)
      Next
      cSql := "CREATE INDEX " + cPhisicalName + " ON " + ::cQualifiedTableName + " (" + cList + ")"
      ::oSql:Commit()
      cSql +=  + IIf(::oSql:lComments, " /* Create regular Index */", "")
      lRet := ::oSql:Exec(cSql, .T.) == SQL_SUCCESS .OR. ::oSql:nRetCode == SQL_SUCCESS_WITH_INFO

      IF lRet
         ::oSql:Commit()

         IF lRet
            cSql := "INSERT INTO " + SR_GetToolsOwner() + "SR_MGMNTINDEXES (TABLE_,SIGNATURE_,IDXNAME_,PHIS_NAME_,IDXKEY_,IDXFOR_,IDXCOL_,TAG_,TAGNUM_) VALUES ( '" + Upper(::cFileName) + "','" + DToS(Date()) + " " + Time() + IIf(lDesc, " D", " A") + "','"
            cSql += Upper(AllTrim(cIndexName)) + "','" + cPhisicalName + "','" + IIf(lSyntheticVirtual, SubStr(cPhysicalVIndexName, 1, 3) + "@", "") + SR_ESCAPESTRING(cList2, ::oSql:nSystemID) + "','" + SR_ESCAPESTRING(cForDB, ::oSql:nSystemID) + "',NULL,'" + cTag + "','" + cNextTagNum  + "' )"
            ::oSql:Exec(cSql, .T.)
            ::oSql:Commit()
         ENDIF
      ENDIF
   ENDIF

   IF !Empty(AllTrim(cConstraintName))

      cConstraintName := Upper(AllTrim(cConstraintName))
      cTargetTable := Upper(AllTrim(cTargetTable))

      For i := 1 To Len(aTargetColumns)

         cListConstraint += aTargetColumns[i]
         cListConstraint += IIf(i == Len(aTargetColumns), "", ",")

         cListConstraint_Source += aConstraintCols[i]
         cListConstraint_Source += IIf(i == Len(aTargetColumns), "", ",")

      Next i

      IF Len(aTargetColumns) > Len(aConstraintCols)

         ::RunTimeErr("29", SR_Msg(29) + " Table: " + ::cFileName + " Index columns list: " + Upper(AllTrim(cListConstraint_Source)) + " Constraint columns list: " + Upper(AllTrim(cListConstraint)))

      ENDIF

      ASize(aConstraintCols, Len(aTargetColumns))

      ::CreateConstraint(::cFileName, aConstraintCols, cTargetTable, aTargetColumns, cConstraintName)

   ENDIF

   ::oSql:Commit()
   ::LoadRegisteredTags()

   aInf := ::oSql:aTableInfo[::cOriginalFN]
   aInf[SR_CACHEINFO_INDEX] := ::aIndexMgmnt

   ::aLastOrdCond := NIL

Return ::sqlOrderListAdd(cIndexName, cTag)

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlClearScope()

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlSetScope(nType, uValue)

   Local uKey
   Local nLenKey
   Local cPart
   Local nCons
   Local nLen
   Local cSep2
   Local cExpr
   Local aNulls
   Local aNotNulls
   Local i
   Local j
   Local cType := ""
   Local lPartialSeek := .F.
   Local cRet
   Local cRet2
   Local nFDec
   Local nFLen
   Local nScoping
   Local nSimpl
   Local nThis
   Local cSep
   Local cQot
   Local cNam
   Local nFeitos
   Local lNull
   Local aFld

   HB_SYMBOL_UNUSED(cType)

   IF Len(::aIndex) > 0 .AND. ::aInfo[SR_AINFO_INDEXORD] > 0

      IF HB_IsBlock(uValue)
         uKey := Eval(uValue)
      ELSE
         uKey := uValue
         IF HB_IsChar(uKey)
            IF Len(uKey) == 0
               uKey := NIL
            ENDIF
         ENDIF
      ENDIF

      Switch nType
      Case TOPSCOPE
         ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_TOP_SCOPE] := uKey
         Exit
      Case BOTTOMSCOPE
         ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_BOTTOM_SCOPE] := uKey

         IF ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_TOP_SCOPE] == ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_BOTTOM_SCOPE]
            IF HB_IsChar(uKey)
               ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_BOTTOM_SCOPE] := uKey + "|"
            ENDIF
         ENDIF
         Exit
      Case TOP_BOTTOM_SCOPE
         ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_TOP_SCOPE] := uKey
         ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_BOTTOM_SCOPE] := uKey
         Exit
      SR_OTHERWISE
         Return -1         // Error
      EndSwitch

      // Create the SQL expression based on the scope data

      ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_SCOPE_SQLEXPR] := NIL
      ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_ORDER_SKIP_UP] := NIL
      ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_ORDER_SKIP_DOWN] := NIL

      IF nType == TOP_BOTTOM_SCOPE .OR. (::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_TOP_SCOPE] != NIL .AND. ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_BOTTOM_SCOPE] != NIL .AND.;
         ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_TOP_SCOPE] == ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_BOTTOM_SCOPE])

         nLen := Max(Len(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS]) - 1, 1)      // -1 to remove RECNO from index key

         Switch ValType(uKey)

         Case "N"
         Case "D"
         Case "L"

            lNull := ::IndexFieldNul(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, 1])
            nFDec := ::IndexFieldDec(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, 1])
            nFLen := ::IndexFieldLen(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, 1])

            cQot := ::QuotedNull(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_TOP_SCOPE], , nFLen, nFDec, , lNull)
            cSep := IIf(cQot == "NULL", " IS ", " = ")
            cNam := ::IndexFieldSQL(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, 1])

            cRet := " " + cNam + cSep + cQot + " "

            IF cQot == "NULL"
               IF HB_IsNumeric(uKey)
                  cRet := "( " + cRet + " OR " + cNam + " = 0 )"
               ELSEIF HB_IsDate(uKey) //ValType(uKey) == "D"
                  cRet := "( " + cRet + " OR " + cNam + " <= " + ::QuotedNull(SToD("19000101"), , nFLen, nFDec, , lNull) + " )"
               ENDIF
            ENDIF

            IF !Empty(cRet)
               ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_SCOPE_SQLEXPR] := " ( " + cRet + " ) "
            ENDIF
            
            Exit

         Case "C"

            ::aQuoted := {}
            ::aDat := {}
            ::aPosition := {}
            ::aSeekXF := {}
            nCons := 0
            nLenKey := Len(uKey)
            cPart := ""
            HB_SYMBOL_UNUSED(cPart)

            // First, split uKey in fields and values according to current index

            For i := 1 To nLen

               aFld := ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i]

               nThis := ::IndexFieldLen(aFld)
               cPart := SubStr(uKey, nCons + 1, nThis)

               IF AllTrim(cPart) == "%"
                  Exit
               ENDIF

               AAdd(::aPosition, aFld[SR_IDXFLD_POS])

               IF Len(aFld) >= SR_IDXFLD_XFORM .AND. aFld[SR_IDXFLD_XFORM] != NIL
                  AAdd(::aSeekXF, IdxBlkPad(aFld[SR_IDXFLD_XFORM], nThis))
               ELSE
                  AAdd(::aSeekXF, NIL)
               ENDIF

               cType := ::IndexFieldType(aFld)
               lNull := ::IndexFieldNul(aFld)
               nFDec := ::IndexFieldDec(aFld)
               HB_SYMBOL_UNUSED(nFDec)
               nFLen := ::IndexFieldLen(aFld)
               HB_SYMBOL_UNUSED(nFLen)

               IF i == 1 .AND. nThis >= Len(uKey)
                  IF uKey == ""
                     Exit
                  ENDIF
               ELSE
                  IF Len(cPart) == 0
                     Exit
                  ENDIF
               ENDIF

               AAdd(::aQuoted, ::QuotedNull(::ConvType(cPart, cType, @lPartialSeek, nThis, SR_SetGoTopOnScope()), .T., , , , lNull))  // This SR_SetGoTopOnScope() here is a NewAge issue.
               AAdd(::aDat,    ::ConvType(RTrim(cPart), cType, , nThis))

               nCons += nThis

               IF nLenKey < nCons
                  Exit
               ENDIF

            Next i

            cRet := ""
            nLen := Min(nLen, Len(::aQuoted))
            nFeitos := 0

            For i := 1 To nLen
               cQot := ::aQuoted[i]
               cNam := ::IndexFieldSQL(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i])

               IF lPartialSeek .AND. i == nLen
                  cSep := " >= "
               ELSE
                  cSep := " = "
               ENDIF

               IF ::aQuoted[i] == "NULL"
                  cSep := IIf(cSep == " = ", " IS ", " IS NOT ")
               ENDIF

               IF i == nLen .AND. "%" $ cQot
                  cSep := " LIKE "
               ENDIF

               nFeitos ++
               cRet += IIf(nFeitos > 1, " AND ", "") + cNam + cSep + cQot + " "
            Next i

            IF !Empty(cRet)
               ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_SCOPE_SQLEXPR] := " ( " + cRet + " ) "
            ENDIF
            
            Exit

         Case "U"
            // Clear scope
            Exit

         SR_OTHERWISE

            ::RuntimeErr("26")
            Return -1

         EndSwitch

      ELSEIF ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_TOP_SCOPE] != NIL .OR. ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_BOTTOM_SCOPE] != NIL

         nLen := Max(Len(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS]) - 1, 1)      // -1 to remove RECNO from index key
         aNulls := {}
         aNotNulls := {}

         For nScoping := TOPSCOPE TO BOTTOMSCOPE

            uKey := ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_TOP_SCOPE + nScoping]
            IF HB_IsString(uKey) //ValType(uKey) == "C"
               IF Right(uKey, 1) == "|" // TODO:
                  uKey := Left(uKey, Len(uKey) - 1)
               ENDIF
            ENDIF

            Switch ValType(uKey)

            Case "N"
            Case "D"
            Case "L"

               lNull := ::IndexFieldNul(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, 1])
               nFDec := ::IndexFieldDec(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, 1])
               nFLen := ::IndexFieldLen(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, 1])

               IF ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_TOP_SCOPE] != NIL
                  cQot := ::QuotedNull(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_TOP_SCOPE], , nFLen, nFDec, , lNull)
                  cSep := IIf(cQot == "NULL", " IS ", " >= ")
                  cNam := ::IndexFieldSQL(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, 1])

                  cRet := " " + cNam + cSep + cQot + " "

                  IF cQot == "NULL"
                     IF HB_IsNumeric(uKey)
                        cRet := "( " + cRet + " OR " + cNam + " >= 0 )"
                     ELSEIF HB_IsDate(uKey) //ValType(uKey) == "D"
                        cRet := "( " + cRet + " OR " + cNam + " >= " + ::QuotedNull(SToD("19000101"), , nFLen, nFDec, , lNull) + " )"
                     ENDIF
                  ENDIF
               ENDIF

               IF ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_BOTTOM_SCOPE] != NIL
                  cQot := ::QuotedNull(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_BOTTOM_SCOPE], , nFLen, nFDec, , lNull)
                  cSep := IIf(cQot == "NULL", " IS ", " <= ")
                  cNam := ::IndexFieldSQL(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, 1])

                  cRet2 := " " + cNam + cSep + cQot + " "

                  IF cQot == "NULL"
                     IF HB_IsNumeric(uKey)
                        cRet2 := "( " + cRet2 + " OR " + cNam + " <= 0 )"
                     ELSEIF HB_IsDate(uKey) //ValType(uKey) == "D"
                        cRet2 := "( " + cRet2 + " OR " + cNam + " <= " + ::QuotedNull(SToD("19000101"), , nFLen, nFDec, , lNull) + " )"
                     ENDIF
                  ENDIF

                  IF Empty(cRet)
                     cRet := cRet2
                  ELSE
                     cRet := cRet + " and " + cRet2
                  ENDIF
               ENDIF
               
               Exit

            Case "C"
            Case "M"

               ::aQuoted := {}
               ::aDat := {}
               ::aPosition := {}
               nCons := 0
               nLenKey := Len(uKey)
               cPart := ""
               HB_SYMBOL_UNUSED(cPart)
               cSep2 := IIf(nScoping == TOPSCOPE, ">", "<")

               // First, split uKey in fields and values according to current index

               For i := 1 To nLen

                  aFld := ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i]

                  nThis := ::IndexFieldLen(aFld)
                  cPart := SubStr(uKey, nCons + 1, nThis)

                  IF Len(AllTrim(cPart)) < nThis .AND. nScoping == BOTTOMSCOPE
                     IF Empty(AllTrim(cPart))
                        cPart := " " + SR_LAST_CHAR
                     ELSE
                        cPart := AllTrim(cPart) + SR_LAST_CHAR
                     ENDIF
                  ENDIF

                  AAdd(::aPosition, aFld[SR_IDXFLD_POS])

                  cType := ::IndexFieldType(aFld)
                  lNull := ::IndexFieldNul(aFld)
                  nFDec := ::IndexFieldDec(aFld)
                  HB_SYMBOL_UNUSED(nFDec)
                  nFLen := ::IndexFieldLen(aFld)
                  HB_SYMBOL_UNUSED(nFLen)

                  IF i == 1 .AND. nThis >= Len(uKey)
                     IF uKey == ""
                        Exit
                     ENDIF
                  ELSE
                     IF Len(cPart) == 0
                        Exit
                     ENDIF
                  ENDIF

                  AAdd(::aQuoted, ::QuotedNull(::ConvType(cPart, cType, @lPartialSeek, nThis), .T., , , , lNull))
                  AAdd(::aDat,    ::ConvType(RTrim(cPart), cType, , nThis))

                  nCons += nThis

                  IF nLenKey < nCons
                     Exit
                  ENDIF

               Next i

               cRet := IIf(Empty(cRet), " (   ( ", cRet + " AND (   ( ")
               nLen := Min(nLen, Len(::aQuoted))

               nSimpl := nLen
               nSimpl := Min(nSimpl, 2)      // 3-key SET SCOPE not allowed.

               For j := 1 To nSimpl

                  nFeitos := 0
                  cExpr := ""

                  For i := 1 To (nLen - j + 1)

                     cQot := ::aQuoted[i]
                     cNam := ::IndexFieldSQL(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i])

                     IF lPartialSeek .AND. i == nLen
                        cSep := IIf(j == 1, " " + cSep2 + "= ", " " + cSep2 + " ")
                     ELSE
                        cSep := IIf(j == 1, " " + cSep2 + "= ", " " + cSep2 + " ")
                     ENDIF

                     nFeitos ++

                     IF IsNull(::aQuoted[i])
                        IF cSep == " >= " .OR. cSep == " <= "
                           cExpr += IIf(nFeitos > 1," AND ", "") + cNam + cSep + " ' " + IIf(cSep == " <= ", SR_LAST_CHAR, "") + "' "
                           AAdd(aNulls, cNam)
                        ELSEIF cSep == " = "
                           AAdd(aNulls, cNam)
                        ELSE
                           cExpr += IIf(nFeitos > 1, " AND ", "") + cNam + cSep + " ' " + SR_LAST_CHAR + "' "
                           AAdd(aNotNulls, cNam)
                        ENDIF
                     ELSE

//                         IF ::oSql:nSystemID == SQLRDD_RDBMS_POSTGR
//                            IF 'INDKEY_' $ Upper(cNam)
//                            altd()
//                               cnam := "substr( " + cNam + ",1," + Str(Len(cQot) - 3) + ")"
//                           ENDIF
//                         ENDIF

                        cExpr += IIf(nFeitos > 1, " AND ", "") + cNam + cSep + cQot + " "
                     ENDIF

                  Next i

                  IF j < nSimpl
                     cRet += cExpr + e" ) OR \r\n ( "
                  ELSE
                     cRet += cExpr
                  ENDIF

               Next j

               cRet += " )   )"
               
               Exit

            Case "U"
               // Clear scope
               Exit

            SR_OTHERWISE

               ::RuntimeErr("26")
               Return -1

            EndSwitch

         Next nScoping

         IF Len(aNulls) > 0 .OR. Len(aNotNulls) > 0
            cRet := "(" + cRet + ") ) "
            For i := 1 To Len(aNulls)
               cRet := " " + aNulls[i] + " IS NULL OR " + cRet
            Next i
            For i := 1 To Len(aNotNulls)
               cRet := " " + aNotNulls[i] + " IS NOT NULL OR " + cRet
            Next i
            cRet := " (" + cRet
         ENDIF

         IF !Empty(cRet)
            ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_SCOPE_SQLEXPR] := cRet
         ENDIF

      ENDIF

      ::Refresh()

      Return 0    // Success

   ENDIF

Return -1         // Failure

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlLock(nType, uRecord)

   Local lRet := .T.
   Local aVet := {}
   Local aResultSet := {}

   HB_SYMBOL_UNUSED(aVet)

   ::sqlGoCold()

   IF nType < 3 .AND. ::aInfo[SR_AINFO_SHARED]
      IF uRecord == NIL .OR. Empty(uRecord) .OR. AScan(::aLocked, uRecord) > 0 .OR. ::aInfo[SR_AINFO_ISINSERT]
         Return .T.
      ENDIF
      IF nType != 2 .AND. Len(::aLocked) > 0
         ::sqlUnlock()
      ENDIF
   ELSE
      ASize(::aLocked, 0)
   ENDIF

   // Sets the timeout to SR_LOCK_TIMEOUT seconds

   ::oSql:SetNextOpt(SQL_ATTR_QUERY_TIMEOUT, SR_LOCK_TIMEOUT)

   IF nType < 3
      IF ::oSql:Exec("SELECT * FROM " + ::cQualifiedTableName + ;
         IIf(nType < 3, " WHERE " + SR_DBQUALIFYM(::cRecnoName) + " = " + ::Quoted(uRecord, , 15, 0), "") + " FOR UPDATE" + ::oSql:cLockWait + ;
         IIf(::oSql:lComments, " /* Line Lock */", ""), .F., .T., @aResultSet, , , , , ::cRecnoName, ::cDeletedName, , ::nLogMode, SQLLOGCHANGES_TYPE_LOCK) != SQL_SUCCESS
         lRet := .F.
      ENDIF
      IF Len(aResultSet) > 0 .AND. lret
         ::UpdateCache(aResultSet)
      ELSE
         lRet := .F.
      ENDIF
   ELSE
      IF !::LockTable(.F., .T.)
         lRet := .F.
      ENDIF
   ENDIF

#if 0
      // Commented 2005/02/04 - It's better to wait forever on a lock than have a corrupt transaction

      IF ::oSql:nSystemID == SQLRDD_RDBMS_POSTGR .AND. !lRet
         // This will BREAK transaction control, but it's the only way to have Postgres responding again
         IF ::oSql:nTransacCount >  0
            ::oSql:Commit()
            ::oSql:nTransacCount := 0
         ENDIF
         ::oSql:Commit()
      ENDIF
#endif

   IF ::aInfo[SR_AINFO_SHARED] .AND. lRet .AND. nType < 3
      AAdd(::aLocked, uRecord)
   ENDIF

   IF lRet .AND. nType == 3
      ::lTableLocked := .T.
   ENDIF

   // Reset stmt timeout
   ::oSql:SetNextOpt(SQL_ATTR_QUERY_TIMEOUT, 0)

Return lRet

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:sqlUnLock(uRecord)

   HB_SYMBOL_UNUSED(uRecord)

   ::sqlGoCold()

   IF ::aInfo[SR_AINFO_SHARED]
      IF Len(::aLocked) > 0 .OR. ::lTableLocked
         ASize(::aLocked, 0)
         IF ::lCanICommitNow()
            ::oSql:Commit()      // This will release all Locks in SQL database
         ENDIF
      ENDIF
      IF ::lTableLocked
         ::UnlockTable()
         ::lTableLocked := .F.
      ENDIF
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

Static Function aOrd(x, y, aPos)

   Local i
   Local cStr1 := ""
   Local cStr2 := ""

   For i := 1 To Len(aPos)
      IF HB_IsDate(x[aPos[i]])
         cStr1 += DToS(x[aPos[i]])
         cStr2 += DToS(y[aPos[i]])
      ELSE
         cStr1 += HB_VALTOSTR(x[aPos[i]])
         cStr2 += HB_VALTOSTR(y[aPos[i]])
      ENDIF
   Next i

Return cStr1 < cStr2

//----------------------------------------------------------------------------//

Static Function aOrdX(x, y, aPos, aXF)    // cache sort honoring expression index transforms

   Local i
   Local u1
   Local u2
   Local cStr1 := ""
   Local cStr2 := ""

   For i := 1 To Len(aPos)
      u1 := IIf(aXF[i] == NIL, x[aPos[i]], Eval(aXF[i], x[aPos[i]]))
      u2 := IIf(aXF[i] == NIL, y[aPos[i]], Eval(aXF[i], y[aPos[i]]))
      IF HB_IsDate(u1)
         cStr1 += DToS(u1)
         cStr2 += DToS(u2)
      ELSE
         cStr1 += HB_VALTOSTR(u1)
         cStr2 += HB_VALTOSTR(u2)
      ENDIF
   Next i

Return cStr1 < cStr2

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:WhereMajor()

   Local i
   Local cRet := ""
   Local nLen
   Local cSep
   Local cNam
   Local c1 := ""
   Local c2 := ""
   Local cRet2
   Local j

   IF ::aInfo[SR_AINFO_INDEXORD] == 0
      cRet2 := ::SolveRestrictors()
      IF !Empty(cRet2)
         cRet2 := " AND " + cRet2
      ENDIF
      Return " WHERE A." + SR_DBQUALIFYM(::cRecnoName) + " >= " + ::QuotedNull(::aLocalBuffer[::hnRecno], .T., , , , .F.) + cRet2
   ENDIF

   IF !::lOrderValid
      Return ""
   ENDIF

   IF ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_ORDER_SKIP_UP] != NIL
      Return ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_ORDER_SKIP_UP]
   ENDIF

   nLen := Len(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS])

   For i := 1 To nLen
      c1 += IIf(!Empty(c1), " AND ", "") + "A." + SR_DBQUALIFYM(::aNames[::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i, 2]]) + " @3" + Str(i - 1, 1)
   Next i

   cRet := "( " + c1 + ") "

   For j := (nLen-1) To 1 Step -1
      c2 := ""
      For i := 1 To j
         cNam := "A." + SR_DBQUALIFYM(::aNames[::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i, 2]])
         Do Case
         Case i == j
            cSep := " @1"  // " > "
         Case i + 1 == j
            cSep := " @2"  // " = "
         Otherwise
            cSep := " @3"  // " >= "
         EndCase
         c2 += IIf(!Empty(c2), " AND ", "") + cNam + cSep + Str(i - 1, 1) + " "
      Next i

      IF !Empty(c2)
         cRet += "OR ( " + c2 + ") "
      ENDIF
   Next j

   cRet2 := ::SolveRestrictors()

   IF !Empty(cRet2)
      cRet2 := " AND " + cRet2
   ENDIF

   cRet := " WHERE ( " + cRet + " )" + cRet2
   ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_ORDER_SKIP_UP] := cRet

Return cRet

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:WhereVMajor(cQot)

   Local cRet
   Local cRet2

   IF ::aInfo[SR_AINFO_INDEXORD] == 0
      cRet2 := ::SolveRestrictors()
      IF !Empty(cRet2)
         cRet2 := " AND " + cRet2
      ENDIF
      Return " WHERE A." + SR_DBQUALIFYM(::cRecnoName) + " >= " + ::QuotedNull(::aLocalBuffer[::hnRecno], .T., , , , .F.) + cRet2
   ENDIF

   IF !::lOrderValid
      Return ""
   ENDIF

   DEFAULT cQot TO (::cAlias)->(&(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_KEY])) + Str(::aInfo[SR_AINFO_RECNO], 15)

   cRet := ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_VIRTUAL_INDEX_EXPR] + " >= '" + SR_ESCAPESTRING(cQot, ::oSql:nSystemID) + "'"
   cRet2 := ::SolveRestrictors()

   IF !Empty(cRet2)
      cRet2 := " AND " + cRet2
   ENDIF

   cRet := " WHERE ( " + cRet + " )" + cRet2

Return cRet

//----------------------------------------------------------------------------//

// Navigation over a key of N columns used to be expressed as N alternatives
// ORed together, which the caller turns into N UNIONed subselects:
//
//    ( a >= x AND b >= y AND c >= z )
// OR ( a >= x AND b =  y AND c >  z )
// OR ( a =  x AND b >  y )
// OR ( a >  x )
//
// PostgreSQL cannot turn that into a single range scan. It reads each branch
// separately, sorts what does not come out in index order, and then has to
// deduplicate the whole thing, because the >= prefixes make the branches
// overlap. Measured on a 500k row table with a 6 column key, one SKIP took
// 159 ms: a HashAggregate over six index scans, two of them behind an
// Incremental Sort of ~61 ms each, with the planner picking the wrong index
// for two branches since a >= prefix is not selective.
//
// The row constructor comparison below says the same thing in the form the
// planner understands, and maps straight onto the multi column btree:
//
//    (a, b, c) >= (x, y, z)
//
// Same query, same 32 rows, 0.19 ms - the plan is a single Index Scan.
// Equivalence was checked over 600 cursor positions on two tables (4 and 6
// column keys, including 27k rows with NULLs in key columns): identical
// result sets everywhere.
//
// Note the >= on the last column is deliberate and is preserved: the current
// record is meant to come back as the first row of the buffer.

METHOD SR_WORKAREA:CanUseRowCompare(aQuot)

   Local cQot

   IF !SR_GetRowCompare()
      Return .F.
   ENDIF

   IF Len(aQuot) < 2
      Return .F.      // a single component already produces a single branch
   ENDIF

   // A NULL in the key takes the IS / IS NOT path, and the expansion also
   // drops such columns from some branches. A row constructor cannot express
   // that, so those keys keep the original form.

   For Each cQot In aQuot
      IF !HB_IsChar(cQot) .OR. cQot == "NULL"
         Return .F.
      ENDIF
   Next

Return .T.

//-------------------------------------------------------------------------------------------------------------------//

METHOD SR_WORKAREA:RowCompareWhere(aQuot, cOper)

   Local i
   Local cCols := ""
   Local cVals := ""

   For i := 1 To Len(aQuot)
      cCols += IIf(Empty(cCols), "", ", ") + ;
               ::IndexFieldSQL(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i])
      cVals += IIf(Empty(cVals), "", ", ") + aQuot[i]
   Next i

Return "( ( " + cCols + " ) " + cOper + " ( " + cVals + " ) ) "

//-------------------------------------------------------------------------------------------------------------------//

// DBF has no NULL: a blank character field is '' and an empty number is 0.
// The library itself only writes NULL because the column allows it -
// QuotedNull() switches to ' '/0 the moment the column is NOT NULL. A NULL
// in a key column breaks column based navigation (old expansion and row
// comparison alike): venda >= '' is unknown when venda IS NULL, and with
// NULLS FIRST the row sorts before the seek position, so SEEK cannot reach
// it. The synthetic index masked this by building the key client side,
// where NULL renders as spaces inside the concatenated string.
//
// So when a regular (non synthetic) index is created, every character and
// numeric key column is normalized here: existing NULLs become ''/0 and the
// column becomes NOT NULL DEFAULT ''/0. Date columns are left alone - an
// empty date stored as NULL already sorts first, like a blank date in xBase.
// Disable with SR_SetIndexNotNull(.F.).

METHOD SR_WORKAREA:EnsureKeyColumnsNotNull(aCols)

   Local uCol
   Local nPos
   Local cName
   Local cEmpty
   Local aInfo
   Local lChanged := .F.

   IF !SR_GetIndexNotNull()
      Return NIL
   ENDIF

   For Each uCol In aCols

      IF HB_IsArray(uCol)
         nPos := uCol[SR_IDXFLD_POS]      // expression component: the underlying column
      ELSE
         nPos := AScan(::aNames, {|x|x == uCol})
      ENDIF

      IF nPos == 0 .OR. !::aFields[nPos, SR_FIELD_NULLABLE]
         Loop
      ENDIF

      IF !::aFields[nPos, SR_FIELD_TYPE] $ "CN"
         Loop                             // dates keep NULL for the empty value
      ENDIF

      cName := SR_DBQUALIFYM(::aNames[nPos])   // PostgreSQL folds unquoted identifiers to lower case
      cEmpty := IIf(::aFields[nPos, SR_FIELD_TYPE] == "C", ;
                    IIf(SR_SETPGSOLDBEHAVIOR(), "''", "' '"), "0")

      // The UPDATE first: SET NOT NULL validates the whole table

      IF ::oSql:Exec("UPDATE " + ::cQualifiedTableName + " SET " + cName + " = " + cEmpty + ;
                     " WHERE " + cName + " IS NULL", .T.) == SQL_SUCCESS .AND. ;
         ::oSql:Exec("ALTER TABLE " + ::cQualifiedTableName + ;
                     " ALTER COLUMN " + cName + " SET DEFAULT " + cEmpty + ;
                     ", ALTER COLUMN " + cName + " SET NOT NULL", .T.) == SQL_SUCCESS

         ::aFields[nPos, SR_FIELD_NULLABLE] := .F.
         lChanged := .T.

      ENDIF

      ::oSql:Commit()

   Next

   // Keep the connection wide table info cache in sync, or a workarea opened
   // from the cache would still believe the column is nullable and write NULL
   // into a column that no longer accepts it

   IF lChanged
      aInfo := ::oSql:aTableInfo[::cOriginalFN]
      aInfo[SR_CACHEINFO_AFIELDS] := ::aFields
   ENDIF

Return NIL

//-------------------------------------------------------------------------------------------------------------------//

METHOD SR_WORKAREA:WherePgsMajor(aQuotedCols, lPartialSeek)

   Local i
   Local aRet := {}
   Local nLen
   Local cSep
   Local cQot
   Local cNam
   Local lNull := NIL
   Local c2
   Local cRet := ""
   Local cRet2
   Local j
   Local aQuot := {}

   DEFAULT lPartialSeek TO .T.

   IF ::aInfo[SR_AINFO_INDEXORD] == 0
      cRet2 := ::SolveRestrictors()
      IF !Empty(cRet2)
         cRet2 := " AND " + cRet2
      ENDIF
      aRet := {"A." + SR_DBQUALIFYM(::cRecnoName) + " >= " + ::Quoted(::aLocalBuffer[::hnRecno], .T., , , , .F.) + cRet2}
   ELSE

      IF Empty(::aInfo[SR_AINFO_INDEXORD])
         Return {}
      ENDIF

      IF !::lOrderValid
         Return {}
      ENDIF

      IF aQuotedCols == NIL
         nLen := Len(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS])
         For i := 1 To nLen
            AAdd(aQuot, ::Quoted(::IndexFieldVal(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i]), .T., , , , lNull))
         Next i
      ELSE
         nLen := Len(aQuotedCols)
         aQuot := aQuotedCols
      ENDIF

      IF lPartialSeek .AND. ::CanUseRowCompare(aQuot)
         AAdd(aRet, ::RowCompareWhere(aQuot, ">="))
         cRet := ::SolveRestrictors()
         IF !Empty(cRet)
            aRet[1] += " AND ( " + cRet + " ) "
         ENDIF
         Return aRet
      ENDIF

      For j := nLen To 1 Step -1

         c2 := ""

         For i := 1 To j
            //lNull := ::IndexFieldNul(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i]) (variable and value not used)
            cQot := aQuot[i]
            cNam := ::IndexFieldSQL(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i])

            Do Case
            Case !lPartialSeek
               cSep := " = "
            Case j == nLen .AND. cQot == "NULL"
               Loop
            Case j == nLen
               cSep := " >= "
            Case i == j .AND. cQot == "NULL"
               cSep := " IS NOT "
            Case i == j
               cSep := " > "
            Case i + 1 == j
               cSep := " = "
            Otherwise
               IF cQot == "NULL"
                  Loop
               ELSE
                  cSep := " >= "
               ENDIF
            EndCase

            c2 += IIf(!Empty(c2), " AND ", "") + cNam + cSep + cQot + " "

         Next i

         IF !Empty(c2)
            AAdd(aRet, "( " + c2 + ") ")
         ENDIF

         IF !lPartialSeek
            Exit
         ENDIF

      Next j

   ENDIF

   cRet := ::SolveRestrictors()

   IF !Empty(cRet)
      cRet := " AND ( " + cRet + " ) "
   ENDIF

   AEval(aRet, {|x, i|HB_SYMBOL_UNUSED(x), aRet[i] += cRet})

Return aRet

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:WhereMinor()

   Local i
   Local cRet := ""
   Local nLen
   Local cSep
   Local cNam
   Local c1 := ""
   Local c2 := ""
   Local cRet2
   Local j

   IF ::aInfo[SR_AINFO_INDEXORD] == 0 .AND. ::aLocalBuffer[::hnRecno] != 0
      cRet2 := ::SolveRestrictors()
      IF !Empty(cRet2)
         cRet2 := " AND " + cRet2
      ENDIF
      Return " WHERE A." + SR_DBQUALIFYM(::cRecnoName) + " <= " + ::QuotedNull(::aLocalBuffer[::hnRecno], .T., , , , .F.) + cRet2
   ENDIF

   IF !::lOrderValid
      Return ""
   ENDIF

   IF ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_ORDER_SKIP_DOWN] != NIL
      Return ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_ORDER_SKIP_DOWN]
   ENDIF

   nLen := Len(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS])

   For i := 1 To nLen
      c1 += IIf(!Empty(c1), " AND ", "") + "A." + SR_DBQUALIFYM(::aNames[::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i, 2]]) + " @6" + Str(i - 1, 1)
   Next i

   cRet += "( " + c1 + ") "

   For j := (nLen-1) To 1 Step -1
      c2 := ""
      For i := 1 To j
         cNam := "A." + SR_DBQUALIFYM(::aNames[::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i, 2]])
         Do Case
         Case i == j
            cSep := " @4"  // " < "
         Case i + 1 == j
            cSep := " @2"  // " = "
         Otherwise
            cSep := " @6"  // " <= "
         EndCase
         c2 += IIf(!Empty(c2), " AND ", "") + cNam + cSep + Str(i - 1, 1) + " "
      Next i

      IF !Empty(c2)
         cRet += IIf(Empty(cRet), "( ", "OR ( ") + c2 + ") "
      ENDIF
   Next j

   cRet2 := ::SolveRestrictors()

   IF !Empty(cRet2)
      cRet2 := " AND " + cRet2
   ENDIF

   cRet := " WHERE ( " + cRet + " )" + cRet2
   ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_ORDER_SKIP_DOWN] := cRet

Return cRet

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:WhereVMinor(cQot)

   Local cRet
   Local cRet2

   IF ::aInfo[SR_AINFO_INDEXORD] == 0 .AND. ::aLocalBuffer[::hnRecno] != 0
      cRet2 := ::SolveRestrictors()
      IF !Empty(cRet2)
         cRet2 := " AND " + cRet2
      ENDIF
      Return " WHERE A." + SR_DBQUALIFYM(::cRecnoName) + " <= " + ::QuotedNull(::aLocalBuffer[::hnRecno], .T., , , , .F.) + cRet2
   ENDIF

   IF !::lOrderValid
      Return ""
   ENDIF

   DEFAULT cQot TO (::cAlias)->(&(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_KEY])) + Str(::aInfo[SR_AINFO_RECNO], 15)

   cRet := ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_VIRTUAL_INDEX_EXPR] + " <= '" + SR_ESCAPESTRING(cQot, ::oSql:nSystemID) + "'"

   cRet2 := ::SolveRestrictors()

   IF !Empty(cRet2)
      cRet2 := " AND " + cRet2
   ENDIF

   cRet := " WHERE ( " + cRet + " )" + cRet2

   ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_ORDER_SKIP_DOWN] := cRet

Return cRet

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:WherePgsMinor(aQuotedCols)

   Local i
   Local aRet := {}
   Local nLen
   Local cSep
   Local cQot
   Local cNam
   Local lNull := NIL
   Local c2 := ""
   Local cRet := ""
   Local cRet2
   Local j
   Local aQuot := {}

   IF ::aInfo[SR_AINFO_INDEXORD] == 0
      cRet2 := ::SolveRestrictors()
      IF !Empty(cRet2)
         cRet2 := " AND " + cRet2
      ENDIF
      aRet := {"A." + SR_DBQUALIFYM(::cRecnoName) + " <= " + ::QuotedNull(::aLocalBuffer[::hnRecno], .T., , , , .F.) + cRet2}
   ELSE

      IF Empty(::aInfo[SR_AINFO_INDEXORD])
         Return {}
      ENDIF

      IF !::lOrderValid
         Return {}
      ENDIF

      IF aQuotedCols == NIL
         nLen := Len(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS])
         For i := 1 To nLen
            cQot := ::Quoted(::IndexFieldVal(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i]), .T., , , , lNull)
            AAdd(aQuot, cQot)
         Next i
      ELSE
         nLen := Len(aQuotedCols)
         aQuot := aQuotedCols
      ENDIF

      IF ::CanUseRowCompare(aQuot)
         AAdd(aRet, ::RowCompareWhere(aQuot, "<="))
         cRet := ::SolveRestrictors()
         IF !Empty(cRet)
            aRet[1] += " AND ( " + cRet + " ) "
         ENDIF
         Return aRet
      ENDIF

      For j := nLen To 1 Step -1

         c2 := ""

         For i := 1 To j

            //lNull := ::IndexFieldNul(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i]) (variable and value not used)
            cQot := aQuot[i]
            cNam := ::IndexFieldSQL(::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS, i])

            Do Case
            Case j == nLen .AND. cQot == "NULL"
               cSep := " IS "
            Case j == nLen
               cSep := " <= "
//                IF 'INDKEY_' $ Upper(CNAM)
//                altd()
//                   cnam := "substr( " + cnam + ",1," + Str(Len(cQot) - 3) + ")"
//                ENDIF

            Case i == j
               cSep := " < "
            Case i + 1 == j
               cSep := " = "
            Otherwise
               IF cQot == "NULL"
                  cSep := " IS "
               ELSE
                  cSep := " <= "
//                   IF "INDKEY_" $ Upper(CNAM)
//                   altd()
//                   cnam := "substr( " + cnam + ",1," + Str(Len(cQot) - 3) + ")"
//                   ENDIF
               ENDIF
            EndCase

            c2 += CatSep(IIf(!Empty(c2), " AND ", ""), cNam, cSep, cQot) + " "

         Next i

         IF !Empty(c2)
            AAdd(aRet, "( " + c2 + ") ")
         ENDIF
      Next j

   ENDIF

   cRet := ::SolveRestrictors()

   IF !Empty(cRet)
      cRet := " AND ( " + cRet + " ) "
   ENDIF

   AEval(aRet, {|x, i|HB_SYMBOL_UNUSED(x), aRet[i] += cRet})

Return aRet

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:DropColRules(cColumn, lDisplayErrorMessage, aDeletedIndexes)

   Local aInd := NIL
   Local i
   Local cPhisicalName
   Local aIndexes
   Local nRet := SQL_SUCCESS
   Local cPhysicalVIndexName

   cColumn := Upper(AllTrim(cColumn))

   aIndexes := {}
   ::oSql:Commit()
   ::oSql:Exec("SELECT PHIS_NAME_, IDXCOL_, IDXKEY_, IDXNAME_ ,TAGNUM_, TAG_ FROM " + SR_GetToolsOwner() + "SR_MGMNTINDEXES WHERE TABLE_ = '" + Upper(::cFileName) + "' ORDER BY IDXNAME_, TAGNUM_", .T., .T., @aIndexes)

   // Check if column is used by any index and drop the index, if necessary.

   For i := 1 To Len(aIndexes)

      IF At(Chr(34) + cColumn + Chr(34), aIndexes[i, 3]) > 0 .OR. At("+" + cColumn + "+", "+" + AllTrim(aIndexes[i, 3]) + "+") > 0 .OR. ;
         (Left(cColumn, 7) == "INDKEY_" .AND. SubStr(cColumn, 8, 3) == SubStr(aIndexes[i, 2], 1, 3))

         // Drop the index

         IF Len(aIndexes) >= i

            cPhisicalName := AllTrim(aIndexes[i, 1])

            IF SubStr(aIndexes[i, 4], 4, 1) == "@"
               cPhysicalVIndexName := SubStr(aInd[4], 1, 3) + SubStr(::cFileName, 1, 25)
            ELSE
               cPhysicalVIndexName := NIL
            ENDIF
            HB_SYMBOL_UNUSED(cPhysicalVIndexName)

            nRet := ::oSql:Exec("DROP INDEX " + cPhisicalName + IIf(::oSql:lComments, " /* Drop index before drop column */", ""), lDisplayErrorMessage)

            ::oSql:Commit()

            // Remove from catalogs

            IF nRet == SQL_SUCCESS .OR. nRet == SQL_SUCCESS_WITH_INFO

               nRet := ::oSql:Exec("DELETE FROM " + SR_GetToolsOwner() + "SR_MGMNTINDEXES WHERE TABLE_ = '" + Upper(::cFileName) + "' AND IDXNAME_ = '" + Upper(AllTrim(aIndexes[i, 4])) + "' AND TAG_ = '" + Upper(AllTrim(aIndexes[i, 6])) + "'" + IIf(::oSql:lComments, " /* Wipe index info */", ""), .F.)

               ::oSql:Commit()

               IF (nRet == SQL_SUCCESS .OR. nRet == SQL_SUCCESS_WITH_INFO .OR. nRet == SQL_NO_DATA_FOUND) .AND. aDeletedIndexes != NIL
                  AAdd(aDeletedIndexes, AClone(aIndexes[i]))
               ENDIF

            ENDIF

            IF !lDisplayErrorMessage .AND. nRet != SQL_SUCCESS .AND. nRet != SQL_SUCCESS_WITH_INFO .AND. nRet != SQL_NO_DATA_FOUND
               SR_LogFile("changestruct.log", {::cFileName, "Warning: DROP INDEX:", cPhisicalName, ::oSql:cSQLError})
            ENDIF

         ENDIF

         ::oSql:Commit()

      ENDIF
   Next i

Return nRet == SQL_SUCCESS .OR. nRet == SQL_SUCCESS_WITH_INFO .OR. nRet == SQL_NO_DATA_FOUND

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:DropColumn(cColumn, lDisplayErrorMessage, lRemoveFromWA)

   Local i
   Local nRet

   DEFAULT lRemoveFromWA TO .F.

   cColumn := Upper(AllTrim(cColumn))

   ::DropColRules(cColumn, .F.)

   nRet := ::oSql:Exec("ALTER TABLE " + ::cQualifiedTableName + " DROP COLUMN " + SR_DBQUALIFYM(cColumn), lDisplayErrorMessage)
   ::oSql:Commit()

   IF !lDisplayErrorMessage .AND. nRet != SQL_SUCCESS .AND. nRet != SQL_SUCCESS_WITH_INFO
      SR_LogFile("changestruct.log", {::cFileName, "Warning: DROP COLUMN:", cColumn, ::oSql:cSQLError})
   ENDIF

   IF lRemoveFromWA
      IF nRet == SQL_SUCCESS .OR. nRet == SQL_SUCCESS_WITH_INFO
         IF (i := AScan(::aNames, cColumn)) > 0
            ADel(::aNames, i)
            ASize(::aNames, Len(::aNames) - 1)
            ADel(::aFields, i)
            ASize(::aFields, Len(::aFields) - 1)
            ::nFields := Len(::aFields)
         ENDIF
      ENDIF
   ENDIF

Return nRet == SQL_SUCCESS .OR. nRet == SQL_SUCCESS_WITH_INFO .OR. nRet == SQL_NO_DATA_FOUND

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:AlterColumns(aCreate, lDisplayErrorMessage, lBakcup)

   Local lRet := .T.
   Local i
   Local cSql
   Local cField
   Local lPrimary
   Local lNotNull
   Local lRet2
   Local aInfo
   Local aMultilang := {}
   Local aField
   Local nPos_
   Local aBack
   Local lDataInBackup := .F.
   Local cTblName := NIL
   Local lCurrentIsMultLang := .F.

   HB_SYMBOL_UNUSED(lCurrentIsMultLang)

   DEFAULT lBakcup TO .T.

   // Release any pending transaction before a DML command

   ::sqlGoCold()

   ::oSql:Commit()
   ::oSql:nTransacCount := 0

   DEFAULT lDisplayErrorMessage TO .T.

   // Check existing column

   For i := 1 To Len(aCreate)

      ASize(aCreate[i], SR_FIELD_INFO_SIZE)

      DEFAULT aCreate[i, SR_FIELD_PRIMARY_KEY] TO 0
      DEFAULT aCreate[i, SR_FIELD_NULLABLE] TO .T.
      DEFAULT aCreate[i, SR_FIELD_MULTILANG] TO MULTILANG_FIELD_OFF

      aCreate[i, SR_FIELD_NAME] := Upper(AllTrim(aCreate[i, SR_FIELD_NAME]))
      cField := aCreate[i, SR_FIELD_NAME]
      lPrimary := aCreate[i, SR_FIELD_PRIMARY_KEY] > 0
      HB_SYMBOL_UNUSED(lPrimary)

      IF (nPos_ := AScan(::aNames, {|x|AllTrim(Upper(x)) == cField})) > 0
         // Column exists

         lCurrentIsMultLang := ::aFields[nPos_, SR_FIELD_MULTILANG]

         IF lBakcup .AND. (!lCurrentIsMultLang)
            // Create backup column
            aBack := {AClone(::aFields[nPos_])}
            aBack[1, 1] := "BACKUP_"
            ::AlterColumns(aBack, lDisplayErrorMessage, .F.)
            ::oSql:Exec("UPDATE " + ::cQualifiedTableName + " SET BACKUP_ = " + SR_DBQUALIFYM(::aFields[nPos_, SR_FIELD_NAME]), lDisplayErrorMessage)
            ::oSql:Commit()
            lDataInBackup := .T.
         ENDIF
      ELSE
         lCurrentIsMultLang := .F.
      ENDIF

      // DROP the column

      IF !(lCurrentIsMultLang .AND. aCreate[i, SR_FIELD_TYPE] $ "MC")

         ::DropColumn(cField, .F.)   // It may be a new column or not - don't care.

         cSql := "ALTER TABLE " + ::cQualifiedTableName
         cSql += " ADD " + "COLUMN " + SR_DBQUALIFYM(AllTrim(cField))
         cSql += " "

         // lNotNull := (!aCreate[i, SR_FIELD_NULLABLE]) .OR. lPrimary
         lNotNull := .F.

      ENDIF

      IF lCurrentIsMultLang .AND. aCreate[i, SR_FIELD_TYPE] $ "MC" .AND. SR_SetMultiLang()

         aField := AClone(aCreate[i])
         AAdd(aMultilang, AClone(aCreate[i]))
         ::oSql:Exec("DELETE FROM " + SR_GetToolsOwner() + "SR_MGMNTLANG WHERE TABLE_ = '" + Upper(::cFileName) + "' AND COLUMN_ = '" + aField[SR_FIELD_NAME] + "'")
         ::oSql:Commit()
         SR_LogFile("changestruct.log", {::cFileName, "Removing MLANG column:", aField[SR_FIELD_NAME]})
         lRet2 := .F.

      ELSE

         IF aCreate[i, SR_FIELD_MULTILANG] .AND. aCreate[i, SR_FIELD_TYPE] $ "MC" .AND. SR_SetMultiLang()
            AAdd(aMultilang, AClone(aCreate[i]))
            aCreate[i, SR_FIELD_TYPE] := "M"
         ENDIF

         Do Case // TODO: switch ?

         Case (aCreate[i, SR_FIELD_TYPE] == "C")
            IF aCreate[i, SR_FIELD_LEN] > s_nMininumVarchar2Size -1 //10
               cSql += "VARCHAR (" + LTrim(Str(aCreate[i, SR_FIELD_LEN], 9, 0)) + ") " + IIf(lNotNull, " NOT NULL", "")
            ELSE
               cSql += "CHAR (" + LTrim(Str(aCreate[i, SR_FIELD_LEN], 9, 0)) + ") " + IIf(lNotNull, " NOT NULL", "")
            ENDIF

         Case (aCreate[i, SR_FIELD_TYPE] == "D")
            cSql += "DATE"

         Case (aCreate[i, SR_FIELD_TYPE] == "L")
            cSql += "BOOLEAN"

         Case (aCreate[i, SR_FIELD_TYPE] == "M")
            cSql += "TEXT"

         Case (aCreate[i, SR_FIELD_TYPE] == "N") .AND. cField == ::cRecnoName
            cSql += "NUMERIC (" + LTrim(Str(aCreate[i, SR_FIELD_LEN], 9, 0)) + "," + LTrim(Str(aCreate[i, SR_FIELD_DEC], 9, 0)) + ") default (nextval('" + ::cOwner + LimitLen(::cFileName, 3) + "_SQ')) NOT NULL UNIQUE"

         Case (aCreate[i, SR_FIELD_TYPE] == "N")
            cSql += "NUMERIC (" + LTrim(Str(aCreate[i, SR_FIELD_LEN], 9, 0)) + "," + LTrim(Str(aCreate[i, SR_FIELD_DEC])) + ")  default 0 " + IIf(lNotNull, " NOT NULL ", "")

         // postgresql datetime
         Case (aCreate[i, SR_FIELD_TYPE] == "T")
            IF aCreate[i, SR_FIELD_LEN] == 4
               cSql += "time  without time zone "
            ELSE
               cSql += "timestamp  without time zone "
            ENDIF

         Otherwise
            SR_MsgLogFile(SR_Msg(9) + cField + " (" + aCreate[i, SR_FIELD_TYPE] + ")")

         EndCase

         lRet2 := ::oSql:Exec(cSql, lDisplayErrorMessage) == SQL_SUCCESS
         ::oSql:Commit()

         lRet := lRet .AND. lRet2

      ENDIF

      IF nPos_ > 0
         ::aFields[nPos_] := AClone(aCreate[i])
         ::aNames[nPos_] := aCreate[i, 1]
         ::aEmptyBuffer[nPos_] := SR_BlankVar(::aFields[Len(::aFields), SR_FIELD_TYPE], ::aFields[Len(::aFields), SR_FIELD_LEN], ::aFields[Len(::aFields), SR_FIELD_DEC])
      ELSE
         AAdd(::aFields, AClone(aCreate[i]))
         AAdd(::aNames, aCreate[i, 1])
         AAdd(::aEmptyBuffer, SR_BlankVar(::aFields[Len(::aFields), SR_FIELD_TYPE], ::aFields[Len(::aFields), SR_FIELD_LEN], ::aFields[Len(::aFields), SR_FIELD_DEC]))
         nPos_ := Len(::aFields)
      ENDIF

      ::nFields := Len(::aFields)
      ASize(::aLocalBuffer, ::nFields)
      ASize(::aSelectList, ::nFields)
      aFill(::aSelectList, 1)           // Next SELECT should include ALL columns

      aInfo := ::oSql:aTableInfo[::cOriginalFN]
      aInfo[SR_CACHEINFO_AFIELDS] := ::aFields
      aInfo[SR_CACHEINFO_ANAMES] := ::aNames
      aInfo[SR_CACHEINFO_ABLANK] := ::aEmptyBuffer

      // Add multilang columns in catalog

      For Each aField In aMultilang
         ::oSql:Exec("INSERT INTO " + SR_GetToolsOwner() + "SR_MGMNTLANG ( TABLE_ , COLUMN_, TYPE_, LEN_, DEC_ ) VALUES ( '" + Upper(::cFileName) + "','" + aField[SR_FIELD_NAME] + "', '" + aField[SR_FIELD_TYPE] + "','" + AllTrim(Str(aField[SR_FIELD_LEN], 8)) + "','" + AllTrim(Str(aField[SR_FIELD_DEC], 8)) + "' )")
         ::oSql:Commit()
         SR_LogFile("changestruct.log", {::cFileName, "Adding MLANG column:", "'" + aField[SR_FIELD_NAME] + "', '" + aField[SR_FIELD_TYPE] + "','" + AllTrim(Str(aField[SR_FIELD_LEN], 8)) + "'"})
         SR_ReloadMLHash(::oSql)
      Next

      aMultilang := {}

      IF lDataInBackup
         // Put data back in column
         //IF ::oSql:nSystemID == SQLRDD_RDBMS_ORACLE .AND. ::aFields[nPos_, SR_FIELD_TYPE] $ "CM"
         //   ::oSql:Exec("UPDATE " + ::cQualifiedTableName + " SET " + SR_DBQUALIFYM(::aFields[nPos_, SR_FIELD_NAME]) + " = RTRIM( BACKUP_ )", lDisplayErrorMessage)
         //ELSE
            IF ::oSql:nSystemID == SQLRDD_RDBMS_POSTGR .AND. ::aFields[nPos_, SR_FIELD_TYPE] != aBack[1, 2]
               IF ::aFields[nPos_, SR_FIELD_TYPE] == "N" .AND. aBack[1, 2] == "C"
                  ::oSql:Exec("UPDATE " + ::cQualifiedTableName + " SET " + SR_DBQUALIFYM(::aFields[nPos_, SR_FIELD_NAME]) + " = BACKUP_::text::numeric::integer", lDisplayErrorMessage)
               //ELSEif ::aFields[nPos_, SR_FIELD_TYPE] == "C" .AND. aBack[1, 2] == "N"
                  //::oSql:Exec("UPDATE " + ::cQualifiedTableName + " SET " + SR_DBQUALIFYM(::aFields[nPos_, SR_FIELD_NAME]) + " = BACKUP_::numeric::integer::text", lDisplayErrorMessage)
               ELSE
                  ::oSql:Exec("UPDATE " + ::cQualifiedTableName + " SET " + SR_DBQUALIFYM(::aFields[nPos_, SR_FIELD_NAME]) + " = BACKUP_", lDisplayErrorMessage)
               ENDIF
            ELSE
               ::oSql:Exec("UPDATE " + ::cQualifiedTableName + " SET " + SR_DBQUALIFYM(::aFields[nPos_, SR_FIELD_NAME]) + " = BACKUP_", lDisplayErrorMessage)
            ENDIF
         //ENDIF
         ::oSql:Commit()
         // Drop backup
         ::DropColumn("BACKUP_", lDisplayErrorMessage)
         lDataInBackup := .F.
      ENDIF

      IF lRet2 .AND. (!aCreate[i, SR_FIELD_NULLABLE])  // Column should be NOT NULL
         ::AddRuleNotNull(aCreate[i, SR_FIELD_NAME])
      ENDIF

   Next i

Return lRet

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:AlterColumnsDirect(aCreate, lDisplayErrorMessage, lBakcup, aRemove)

   Local lRet := .T.
   Local i
   Local cSql
   Local cField
   Local lPrimary
   Local lNotNull
   Local lRet2
   Local aInfo
   Local aMultilang := {}
   Local aField
   Local nPos_
   Local aBack
   Local lDataInBackup := .F.
   Local cTblName := NIL
   Local lCurrentIsMultLang := .F.
   Local nPos
   Local cSql2 := ""
   Local cSql3 := ""

   HB_SYMBOL_UNUSED(lCurrentIsMultLang)

   DEFAULT lBakcup TO .T.

   // Release any pending transaction before a DML command

   ::sqlGoCold()

   ::oSql:Commit()
   ::oSql:nTransacCount := 0

   DEFAULT lDisplayErrorMessage TO .T.

   // Check existing column

   For i := 1 To Len(aCreate)

      ASize(aCreate[i], SR_FIELD_INFO_SIZE)

      DEFAULT aCreate[i, SR_FIELD_PRIMARY_KEY] TO 0
      DEFAULT aCreate[i, SR_FIELD_NULLABLE] TO .T.
      DEFAULT aCreate[i, SR_FIELD_MULTILANG] TO MULTILANG_FIELD_OFF

      aCreate[i, SR_FIELD_NAME] := Upper(AllTrim(aCreate[i, SR_FIELD_NAME]))
      cField := aCreate[i, SR_FIELD_NAME]
      lPrimary := aCreate[i, SR_FIELD_PRIMARY_KEY] > 0
      HB_SYMBOL_UNUSED(lPrimary)

      IF (nPos_ := AScan(::aNames, {|x| AllTrim(Upper(x)) == cField})) > 0
         // Column exists

         lCurrentIsMultLang := ::aFields[nPos_, SR_FIELD_MULTILANG]

         IF lBakcup .AND. (!lCurrentIsMultLang)
            // Create backup column
            aBack := {AClone(::aFields[nPos_])}
            aBack[1, 1] := "BACKUP_"
            ::AlterColumns(aBack, lDisplayErrorMessage, .F.)
            ::oSql:Exec("UPDATE " + ::cQualifiedTableName + " SET BACKUP_ = " + SR_DBQUALIFYM(::aFields[nPos_, SR_FIELD_NAME]), lDisplayErrorMessage)
            ::oSql:Commit()
            lDataInBackup := .T.
         ENDIF
      ELSE
         lCurrentIsMultLang := .F.
      ENDIF

      // DROP the column

      IF !(lCurrentIsMultLang .AND. aCreate[i, SR_FIELD_TYPE] $ "MC")

         cSql := "ALTER TABLE " + ::cQualifiedTableName
         cSql += " ALTER " + SR_DBQUALIFYM(AllTrim(cField)) + " TYPE "
         cSql += " "

         // lNotNull := (!aCreate[i, SR_FIELD_NULLABLE]) .OR. lPrimary
         lNotNull := .F.

      ENDIF

      IF lCurrentIsMultLang .AND. aCreate[i, SR_FIELD_TYPE] $ "MC" .AND. SR_SetMultiLang()

         aField := AClone(aCreate[i])
         AAdd(aMultilang, AClone(aCreate[i]))
         ::oSql:Exec("DELETE FROM " + SR_GetToolsOwner() + "SR_MGMNTLANG WHERE TABLE_ = '" + Upper(::cFileName) + "' AND COLUMN_ = '" + aField[SR_FIELD_NAME] + "'")
         ::oSql:Commit()
         SR_LogFile("changestruct.log", {::cFileName, "Removing MLANG column:", aField[SR_FIELD_NAME]})
         lRet2 := .F.

      ELSE

         IF aCreate[i, SR_FIELD_MULTILANG] .AND. aCreate[i, SR_FIELD_TYPE] $ "MC" .AND. SR_SetMultiLang()
            AAdd(aMultilang, AClone(aCreate[i]))
            aCreate[i, SR_FIELD_TYPE] := "M"
         ENDIF

         Do Case // TODO: switch ?

         Case (aCreate[i, SR_FIELD_TYPE] == "C") .AND. ::oSql:nSystemID == SQLRDD_RDBMS_POSTGR
            IF aCreate[i, SR_FIELD_LEN] > 10
               cSql += "VARCHAR (" + LTrim(Str(aCreate[i, SR_FIELD_LEN], 9, 0)) + ") " + IIf(lNotNull, " NOT NULL", "")
            ELSE
               cSql += "CHAR (" + LTrim(Str(aCreate[i, SR_FIELD_LEN], 9, 0)) + ") " + IIf(lNotNull, " NOT NULL", "")
            ENDIF

         Case (aCreate[i, SR_FIELD_TYPE] == "M")
            cSql += "TEXT"

         Case (aCreate[i, SR_FIELD_TYPE] == "N") .AND. cField == ::cRecnoName
            cSql += "NUMERIC (" + LTrim(Str(aCreate[i, SR_FIELD_LEN], 9, 0)) + "," + LTrim(Str(aCreate[i, SR_FIELD_DEC], 9, 0)) + ") default (nextval('" + ::cOwner + LimitLen(::cFileName, 3) + "_SQ')) NOT NULL UNIQUE"

         Case (aCreate[i, SR_FIELD_TYPE] == "N")
            cSql += "NUMERIC (" + LTrim(Str(aCreate[i, SR_FIELD_LEN], 9, 0)) + "," + LTrim(Str(aCreate[i, SR_FIELD_DEC])) + ")" //
            nPos := AScan(::aFields, {|x|AllTrim(Upper(x[1])) == AllTrim(Upper(cField))})
            IF nPos >0
               IF ::aFields[nPos, SR_FIELD_TYPE] == "C"
                  cSql += " using " + cField + "::numeric "
               ENDIF
            ENDIF
            cSql2 := "ALTER TABLE " + ::cQualifiedTableName
            cSql2 := cSql2 + " ALTER " + SR_DBQUALIFYM(AllTrim(cField)) + " SET DEFAULT 0"

            IF lNotNull
               cSql3 := "ALTER TABLE " + ::cQualifiedTableName
               cSql3 := cSql3 + " ALTER " + SR_DBQUALIFYM(AllTrim(cField)) + " SET "
               cSql3 := cSql3 + " NOT NULL "
            ENDIF

         Otherwise
            SR_MsgLogFile(SR_Msg(9) + cField + " (" + aCreate[i, SR_FIELD_TYPE] + ")")

         EndCase

         lRet2 := ::oSql:Exec(cSql, lDisplayErrorMessage) == SQL_SUCCESS
         ::oSql:Commit()
         IF !Empty(cSql2)
             ::osql:Exec(cSql2, lDisplayErrorMessage)
             ::osql:Commit()
         ENDIF
         IF !Empty(cSql3)
             ::osql:Exec(cSql3, lDisplayErrorMessage)
             ::osql:Commit()
         ENDIF

         lRet := lRet .AND. lRet2

      ENDIF

      IF nPos_ > 0
         ::aFields[nPos_] := AClone(aCreate[i])
         ::aNames[nPos_] := aCreate[i, 1]
         ::aEmptyBuffer[nPos_] := SR_BlankVar(::aFields[Len(::aFields), SR_FIELD_TYPE], ::aFields[Len(::aFields), SR_FIELD_LEN], ::aFields[Len(::aFields), SR_FIELD_DEC])
      ELSE
         AAdd(::aFields, AClone(aCreate[i]))
         AAdd(::aNames, aCreate[i, 1])
         AAdd(::aEmptyBuffer, SR_BlankVar(::aFields[Len(::aFields), SR_FIELD_TYPE], ::aFields[Len(::aFields), SR_FIELD_LEN], ::aFields[Len(::aFields), SR_FIELD_DEC]))
         nPos_ := Len(::aFields)
      ENDIF

      ::nFields := Len(::aFields)
      ASize(::aLocalBuffer, ::nFields)
      ASize(::aSelectList, ::nFields)
      aFill(::aSelectList, 1)           // Next SELECT should include ALL columns

      aInfo := ::oSql:aTableInfo[::cOriginalFN]
      aInfo[SR_CACHEINFO_AFIELDS] := ::aFields
      aInfo[SR_CACHEINFO_ANAMES] := ::aNames
      aInfo[SR_CACHEINFO_ABLANK] := ::aEmptyBuffer

      // Add multilang columns in catalog

      For Each aField In aMultilang
         ::oSql:Exec("INSERT INTO " + SR_GetToolsOwner() + "SR_MGMNTLANG ( TABLE_ , COLUMN_, TYPE_, LEN_, DEC_ ) VALUES ( '" + Upper(::cFileName) + "','" + aField[SR_FIELD_NAME] + "', '" + aField[SR_FIELD_TYPE] + "','" + AllTrim(Str(aField[SR_FIELD_LEN], 8)) + "','" + AllTrim(Str(aField[SR_FIELD_DEC], 8)) + "' )")
         ::oSql:Commit()
         SR_LogFile("changestruct.log", {::cFileName, "Adding MLANG column:", "'" + aField[SR_FIELD_NAME] + "', '" + aField[SR_FIELD_TYPE] + "','" + AllTrim(Str(aField[SR_FIELD_LEN], 8)) + "'"})
         SR_ReloadMLHash(::oSql)
      Next

      aMultilang := {}

      IF lDataInBackup
         // Put data back in column
         ::oSql:Exec("UPDATE " + ::cQualifiedTableName + " SET " + SR_DBQUALIFYM(::aFields[nPos_, SR_FIELD_NAME]) + " = BACKUP_", lDisplayErrorMessage)
         ::oSql:Commit()
         // Drop backup
         ::DropColumn("BACKUP_", lDisplayErrorMessage)
         lDataInBackup := .F.
      ENDIF

      IF lRet2 .AND. (!aCreate[i, SR_FIELD_NULLABLE])  // Column should be NOT NULL
         ::AddRuleNotNull(aCreate[i, SR_FIELD_NAME])
      ENDIF

      IF lRet2
         nPos := AScan(aRemove, {|x|AllTrim(Upper(x[1])) == AllTrim(Upper(cField))})
         IF nPos >0
            hb_ADel(aRemove, nPos, .T.)
         ENDIF
      ENDIF

   Next i

Return lRet

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:OrdSetForClause(cFor, cForxBase)

   Local i
   Local cOut := ""
   Local cWord := ""
   Local cWordUpper

   HB_SYMBOL_UNUSED(cForxBase)

   cFor := AllTrim(cFor)

   IF ::aInfo[SR_AINFO_INDEXORD] > 0

      For i := 1 To Len(cFor)
         IF !IsDigit(SubStr(cFor, i, 1)) .AND. !IsAlpha(SubStr(cFor, i, 1)) .AND. SubStr(cFor, i, 1) != "_"
            cWordUpper := Upper(cWord)
            IF Len(cWord) > 0 .AND. AScan(::aNames, {|x|x == cWordUpper}) > 0
               cOut += "A." + SR_DBQUALIFYM(cWordUpper) + SubStr(cFor, i, 1)
            ELSE
               cOut += cWord + SubStr(cFor, i, 1)
            ENDIF
            cWord := ""
         ELSEIF IsDigit(SubStr(cFor, i, 1)) .OR. IsAlpha(SubStr(cFor, i, 1)) .OR. SubStr(cFor, i, 1) = "_"
            cWord += SubStr(cFor, i, 1)
         ELSE
           cOut += SubStr(cFor, i, 1)
         ENDIF
      Next i

      IF Len(cWord) > 0
         cWordUpper := Upper(cWord)
         IF AScan(::aNames, {|x|x == cWordUpper}) > 0
            cOut += "A." + SR_DBQUALIFYM(cWordUpper) + SubStr(cFor, i, 1)
         ELSE
            cOut += cWord + SubStr(cFor, i, 1)
         ENDIF
      ENDIF

      ::cFor := cOut
      ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_FOR_CLAUSE] := cOut
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:ParseForClause(cFor)

   Local i
   Local cOut := ""
   Local cWord := ""
   Local cWordUpper

   cFor := AllTrim(cFor)

   For i := 1 To Len(cFor)

      IF SubStr(cFor, i, 1) == Chr(34)
         cFor := stuff(cFor, i, 1, "'")
      ENDIF

      IF !IsDigit(SubStr(cFor, i, 1)) .AND. !IsAlpha(SubStr(cFor, i, 1)) .AND. SubStr(cFor, i, 1) != "_"

         IF SubStr(cFor, i, 1) == "-" .AND. SubStr(cFor, i + 1, 1) == ">"        // Remove ALIAS
            cWord := ""
            i ++
            Loop
         ENDIF

         cWordUpper := Upper(cWord)
         IF Len(cWord) > 0 .AND. AScan(::aNames, {|x|x == cWordUpper}) > 0
            cOut += "A." + SR_DBQUALIFYM(cWordUpper)
         ELSE
            cOut += cWord
         ENDIF

         IF SubStr(cFor, i, 1) == "." .AND. Lower(SubStr(cFor, i + 1, 1)) $ "aon"       // .AND. .OR.
            IF Lower(SubStr(cFor, i, 5)) == ".and."
               cOut += " AND "
               i += 4
               Loop
            ENDIF
            IF Lower(SubStr(cFor, i, 5)) == ".not."
               cOut += " ! "
               i += 4
               Loop
            ENDIF
            IF Lower(SubStr(cFor, i, 4)) == ".or."
               cOut += " OR "
               i += 3
               Loop
            ENDIF
         ENDIF

         cOut += SubStr(cFor, i, 1)
         cWord := ""
      ELSEIF IsDigit(SubStr(cFor, i, 1)) .OR. IsAlpha(SubStr(cFor, i, 1)) .OR. SubStr(cFor, i, 1) = "_"
         cWord += SubStr(cFor, i, 1)
      ELSE
         cOut += SubStr(cFor, i, 1)
      ENDIF

   Next i

   IF Len(cWord) > 0
      cWordUpper := Upper(cWord)
      IF AScan(::aNames, {|x|x == cWordUpper}) > 0
         cOut += "A." + SR_DBQUALIFYM(cWordUpper) + SubStr(cFor, i, 1)
      ELSE
         cOut += cWord + SubStr(cFor, i, 1)
      ENDIF
   ENDIF

   IF Upper(StrTran(cOut, " ", "")) == "!DELETED()"
      cOut := "A." + SR_DBQUALIFYM(::cDeletedName) + " = ' '"
   ENDIF

Return cOut

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:AddRuleNotNull(cColumn)

   Local lOk := .T.
   Local nCol
   Local nRet := SQL_ERROR
   Local uVal

   nCol := AScan(::aNames, {|x|AllTrim(Upper(x)) == AllTrim(Upper(cColumn))})

   IF nCol > 0
      Switch ::aFields[nCol, SR_FIELD_TYPE]
      Case "C"
         uVal := "' '"
         Exit
      Case "D"
         uVal := SR_cDBValue(SToD("17550101"))
         Exit
      Case "N"
         uVal := "0"
         Exit
      SR_OTHERWISE
         lOk := .F.
//         ::RunTimeErr("", "Cannot change NULL constraint to datatype: " + ::aFields[nCol, SR_FIELD_TYPE])
      EndSwitch

      ::oSql:Commit()

      IF !lOk
         Return .F.
      ENDIF

      lOk := .F.

      nRet := ::oSql:Exec("UPDATE " +  ::cQualifiedTableName + " SET " + cColumn + " = " + uVal + " WHERE " + cColumn + " IS NULL", .F.)

      IF nRet == SQL_SUCCESS .OR. nRet == SQL_SUCCESS_WITH_INFO .OR. nRet == SQL_NO_DATA_FOUND

         ::oSql:Commit()

         nRet := ::oSql:Exec("ALTER TABLE " + ::cQualifiedTableName + " ALTER COLUMN " + cColumn + " SET NOT NULL", .F.)
      ENDIF
   ENDIF

   IF nRet == SQL_SUCCESS .OR. nRet == SQL_SUCCESS_WITH_INFO .OR. nRet == SQL_NO_DATA_FOUND
      lOk := .T.
      ::aFields[nCol, SR_FIELD_NULLABLE] := .F.
   ENDIF

Return lOk

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:DropRuleNotNull(cColumn)

   Local lOk := .T.
   Local nCol
   Local nRet := SQL_ERROR

   nCol := AScan(::aNames, {|x|AllTrim(Upper(x)) == AllTrim(Upper(cColumn))})

   IF nCol > 0

      ::oSql:Commit()

      nRet := ::oSql:Exec("ALTER TABLE " + ::cQualifiedTableName + " ALTER COLUMN " + cColumn + " SET NULL", .F.)
   ENDIF

   IF nRet == SQL_SUCCESS .OR. nRet == SQL_SUCCESS_WITH_INFO .OR. nRet == SQL_NO_DATA_FOUND
      lOk := .T.
      ::aFields[nCol, SR_FIELD_NULLABLE] := .F.
   ENDIF

Return lOk

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:DropConstraint(cTable, cConstraintName, lFKs, cConstrType)

   Local lOk := .T.
   Local cSql
   Local aLine := {}
   Local aRet := {}
   Local aRet2 := {}

   cTable := Upper(AllTrim(cTable))
   cConstraintName := Upper(AllTrim(cConstraintName))

   DEFAULT lFKs TO .T.

   IF cConstrType == NIL
      cConstrType := ""
   ENDIF

   cSql := "SELECT "
   cSql += "   A.SOURCETABLE_ , A.TARGETTABLE_, A.CONSTRNAME_, A.CONSTRTYPE_ "
   cSql += "FROM "
   cSql +=     SR_GetToolsOwner() + "SR_MGMNTCONSTRAINTS A "
   cSql += "WHERE "
   cSql += "       A.SOURCETABLE_ = '" + cTable          + "' "
   cSql += "   AND A.CONSTRNAME_  = '" + cConstraintName + "' "

   aRet := {}
   ::oSql:Exec(cSql, .T., .T., @aRet)

   IF Len(aRet) == 1

      IF lFKs .AND. AllTrim(aRet[1, 4]) == "PK"

         cSql := "SELECT "
         cSql += "   A.SOURCETABLE_ , A.TARGETTABLE_, A.CONSTRNAME_, A.CONSTRTYPE_ "
         cSql += "FROM "
         cSql +=    SR_GetToolsOwner() + "SR_MGMNTCONSTRAINTS A "
         cSql += "WHERE "
         cSql += "       A.TARGETTABLE_   = '" + cTable + "' "
         cSql += "   AND A.CONSTRTYPE_    = 'FK' "
         cSql += "ORDER BY "
         cSql += "   A.SOURCETABLE_ , A.CONSTRNAME_ "

         aRet2 := {}
         ::oSql:Exec(cSql, .T., .T., @aRet2)

         For Each aLine In aRet2

            ::DropConstraint(AllTrim(aLine[1]), AllTrim(aLine[3]), .F., AllTrim(aLine[4]))

         Next

         ::DropConstraint(cTable, cConstraintName, .F., "PK")

      ELSE

         cSql := "ALTER TABLE " + ::cOwner + SR_DBQUALIFYM(cTable) + " DROP CONSTRAINT " + cConstraintName + IIf(::oSql:lComments, " /* Create Constraint */", "")

         lOk := ::oSql:Exec(cSql,.T.) == SQL_SUCCESS .OR. ::oSql:nRetCode == SQL_SUCCESS_WITH_INFO
         ::oSql:Commit()

         IF lOk
            ::oSql:Exec("DELETE FROM " + SR_GetToolsOwner() + "SR_MGMNTCONSTRAINTS   WHERE SOURCETABLE_ = '" + cTable + "' AND CONSTRNAME_ = '" + cConstraintName + "'" + IIf(::oSql:lComments, " /* Wipe constraint info 01 */", ""), .T.)
            ::oSql:Commit()
             ::oSql:Exec("DELETE FROM " + SR_GetToolsOwner() + "SR_MGMNTCONSTRSRCCOLS WHERE SOURCETABLE_ = '" + cTable + "' AND CONSTRNAME_ = '" + cConstraintName + "'" + IIf(::oSql:lComments, " /* Wipe constraint info 01 */", ""),.T.)
              ::oSql:Commit()
             ::oSql:Exec("DELETE FROM " + SR_GetToolsOwner() + "SR_MGMNTCONSTRTGTCOLS WHERE SOURCETABLE_ = '" + cTable + "' AND CONSTRNAME_ = '" + cConstraintName + "'" + IIf(::oSql:lComments, " /* Wipe constraint info 01 */", ""),.T.)
            ::oSql:Commit()
         ENDIF

      ENDIF

   ENDIF

Return lOk

//----------------------------------------------------------------------------//

METHOD SR_WORKAREA:CreateConstraint(cSourceTable, aSourceColumns, cTargetTable, aTargetColumns, cConstraintName)

   Local i
   Local cSql
   Local lRet
   Local aRet := {}
   Local nCol
   Local lPk := .F.
   Local aRecreateIndex := {}
   Local cSourceColumns := ""
   Local cTargetColumns := ""
   Local cCols

   HB_SYMBOL_UNUSED(lPk)

   cSourceTable := Upper(AllTrim(cSourceTable))
   cTargetTable := Upper(AllTrim(cTargetTable))
   cConstraintName := Upper(AllTrim(cConstraintName))

   // You can pass constraint KEY as a list or as array
   IF HB_IsArray(aTargetColumns) .AND. Len(aTargetColumns) > 0 .AND. HB_IsArray(aTargetColumns[1])
      aTargetColumns := aTargetColumns[1]
   ENDIF

   // check if the constraint already exists....
   ::oSql:Exec("SELECT A.CONSTRNAME_ FROM " + SR_GetToolsOwner() + "SR_MGMNTCONSTRAINTS A WHERE A.SOURCETABLE_ = '" + cSourceTable + "' AND A.CONSTRNAME_ = '" + cConstraintName + "'", .F., .T., @aRet)

   IF Len(aRet) == 0
      For i := 1 To Len(aSourceColumns)
         cSourceColumns += SR_DBQUALIFYM(aSourceColumns[i])
         cSourceColumns += IIf(i == Len(aSourceColumns), "", ",")
      Next i

      For i := 1 To Len(aTargetColumns)
         cTargetColumns += SR_DBQUALIFYM(aTargetColumns[i])
         cTargetColumns += IIf(i == Len(aTargetColumns), "", ",")
      Next i

      // ? "OK", AllTrim(::cFileName) , AllTrim(cTargetTable) , Upper(AllTrim(cSourceColumns)) , Upper(AllTrim(cTargetColumns))
      lPk := (AllTrim(::cFileName) == AllTrim(cTargetTable) .AND. Upper(AllTrim(cSourceColumns)) == Upper(AllTrim(cTargetColumns)))

      IF lPk   // primary key, so lets perform an alter column setting not null property first...

         For i := 1 To Len(aTargetColumns)

            nCol := AScan(::aNames, {|x|Upper(AllTrim(x)) == Upper(AllTrim(aTargetColumns[i]))})

            IF nCol > 0 .AND. ::aFields[nCol, SR_FIELD_NULLABLE]
               IF !::AddRuleNotNull(aTargetColumns[i])
                  ::RunTimeErr("30", SR_Msg(30) + " Table: " + ::cFileName + " Column: " + aTargetColumns[i])
               ENDIF
            ENDIF

         Next i

         For i := 1 To Len(aRecreateIndex)
            cCols := StrTran(StrTran(StrTran(AllTrim(aRecreateIndex[i, 3]), ::cRecnoName, ""), ["], ""), ",", "+") // this comment fixes my stupid text editor's colorizer"
            IF cCols[Len(cCols)] == "+"
               cCols := Left(cCols,(Len(cCols) - 1))
            ENDIF
            ::sqlOrderCreate(AllTrim(aRecreateIndex[i, 4]), cCols , AllTrim(aRecreateIndex[i, 6]))
         Next i

      ENDIF

      cSourceColumns := StrTran(cSourceColumns, Chr(34), "")
      cTargetColumns := StrTran(cTargetColumns, Chr(34), "")
      IF lPk
         cSql := "ALTER TABLE " + ::cOwner + StrTran(SR_DBQUALIFYM(cSourceTable), Chr(34), "") + " ADD CONSTRAINT " + cConstraintName + " PRIMARY KEY (" + cTargetColumns + ")"
      ELSE
         cSql := "ALTER TABLE " + ::cOwner + StrTran(SR_DBQUALIFYM(cSourceTable), Chr(34), "") + " ADD CONSTRAINT " + cConstraintName + " FOREIGN KEY (" + cSourceColumns + ") REFERENCES " + ::cOwner + StrTran(SR_DBQUALIFYM(cTargetTable), Chr(34), "") + " (" + cTargetColumns + ")"
      ENDIF

      cSql +=  + IIf(::oSql:lComments, " /* Create constraint */", "")

      ::oSql:Commit()
      lRet := ::oSql:Exec(cSql, .T.) == SQL_SUCCESS .OR. ::oSql:nRetCode == SQL_SUCCESS_WITH_INFO

      IF lRet

         ::oSql:Commit()

         cSql := "INSERT INTO " + SR_GetToolsOwner() + "SR_MGMNTCONSTRAINTS "
         cSql += "   (SOURCETABLE_ , TARGETTABLE_, CONSTRNAME_, CONSTRTYPE_) "
         cSql += "VALUES "
         cSql += "   ('" + cSourceTable + "','" + cTargetTable + "', '" + cConstraintName + "','"
         cSql +=     IIf(lPk, "PK", "FK") + "')"
         ::oSql:Exec(cSql, .T.)

         // aSourceColumns and aTargetColumns arrays has the same size (does it? sure???), so we can use just one loop...
         For i := 1 To Len(aSourceColumns)

            cSql := "INSERT INTO " + SR_GetToolsOwner() + "SR_MGMNTCONSTRSRCCOLS "
            cSql += "   (SOURCETABLE_, CONSTRNAME_, ORDER_, SOURCECOLUMN_) "
            cSql += "VALUES "
            cSql += " ('" + cSourceTable + "','" + cConstraintName + "','" + StrZero(i, 2) + "','" + aSourceColumns[i] + "')"
            ::oSql:Exec(cSql, .T.)

            cSql := "INSERT INTO " + SR_GetToolsOwner() + "SR_MGMNTCONSTRTGTCOLS "
            cSql += "   (SOURCETABLE_, CONSTRNAME_, ORDER_, TARGETCOLUMN_) "
            cSql += "VALUES "
            cSql += " ('" + cSourceTable + "','" + cConstraintName + "','" + StrZero(i, 2) + "','" + aTargetColumns[i] + "')"
            ::oSql:Exec(cSql, .T.)

         Next i

         ::oSql:Commit()

      ENDIF

   ENDIF

Return NIL

//----------------------------------------------------------------------------//

Static Function CatSep(cP, cNam, cSep, cQot)

   Local cRet := ""

   IF cQot == "NULL"
      Do Case
      Case cSep == " >= "
         cRet := ""
      Case cSep == " = " .OR. cSep == " <= "
         cRet := cP + cNam + " IS NULL"
      Case cSep == " > "
         cRet := cP + cNam + " IS NOT NULL"
      Case cSep == " < "      // Query is dead (Killed)
         cRet := cP + " 0 = 1"
      EndCase
   ELSE
      cRet := cP + cNam + cSep + cQot
   ENDIF

Return cRet

//----------------------------------------------------------------------------//

Static Function LimitLen(cStr, nLen)

   IF Len(cStr) > (SR_MAX_TABLE_NAME_LENGHT - nLen)
      Return SubStr(cStr, 1, SR_MAX_TABLE_NAME_LENGHT - nLen)
   ENDIF

Return cStr

//----------------------------------------------------------------------------//

FUNCTION SR_TCNextRecord(oWA)

   Local aRet := {}

   oWA:Exec("SELECT coalesce(max(R_E_C_N_O_),0) + 1 AS R_E_C_N_O_ FROM " + SR_DBQUALIFYM(oWA:cFileName), .F., .T., @aRet)

Return IIf(Len(aRet) > 0, aRet[1, 1], 0)

//----------------------------------------------------------------------------//

FUNCTION SR_SetMininumVarchar2Size(n)

   s_nMininumVarchar2Size := n

Return NIL

//----------------------------------------------------------------------------//
