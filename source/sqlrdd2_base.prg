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

Static s_lUseXmlField := .F.
Static s_lUseJSONField := .F.

Static s_lGoTopOnFirstInteract := .T.
Static s_lUseDTHISTAuto := .F.
Static s_nLineCountResult := 0
Static s_cGlobalOwner := ""
Static s_cMySqlMemoDataType := "MEDIUMBLOB" // TODO: used only by MySQL/MariaDB
Static s_cMySqlNumericDataType := "REAL" // TODO: used only by MySQL/MariaDB
Static s_lUseDBCatalogs := .F.
Static s_lAllowRelationsInIndx := .F.
Static s_lOracleSyntheticVirtual := .T. // TODO: used only by Oracle

//----------------------------------------------------------------------------//

CLASS SR_BASE_WORKAREA

   // TODO: add here common properties and methods

   CLASSDATA nCnt
   CLASSDATA cWSID
   CLASSDATA aExclusive       AS ARRAY    INIT {}
   CLASSDATA nOperat          AS NUMERIC  INIT 0

   DATA aInfo         AS ARRAY INIT {.T., .T., .F., 0, 0, 0, .F., .F., 0, 0, .F., .F., 0, 0, .T., 0, .F., 0, .F., 0, 0, 0, 0, 0}  // See sqlrdd.ch, SR_AINFO_*
   DATA aLocked       AS ARRAY INIT {}
   DATA aIndex        AS ARRAY INIT {}
   DATA aIndexMgmnt   AS ARRAY INIT {}
   DATA aConstrMgmnt  AS ARRAY INIT {}
   DATA aCache        AS ARRAY INIT Array(SR_CACHE_PAGE_SIZE * 3)
   DATA aLocalBuffer  AS ARRAY INIT {}
   DATA aOldBuffer    AS ARRAY INIT {}
   DATA aEmptyBuffer  AS ARRAY INIT {}
   DATA aSelectList   AS ARRAY INIT {}

   DATA nThisArea     AS NUMERIC INIT 0
   DATA nFetchSize    AS NUMERIC INIT SR_FetchSize()

   DATA cOwner        AS CHARACTER INIT ""
   DATA cColPK        AS CHARACTER INIT ""
   DATA cFor          AS CHARACTER INIT ""
   DATA cScope        AS CHARACTER INIT ""
   DATA cOriginalFN   AS CHARACTER INIT ""
   DATA cRights       AS CHARACTER INIT ""
   DATA cRecnoName    AS CHARACTER INIT ""
   DATA cDeletedName  AS CHARACTER INIT ""

   DATA cQualifiedTableName  AS CHARACTER
   DATA lTableIsSelect       INIT .F.

   DATA Optmizer_1s
   DATA Optmizer_1e
   DATA Optmizer_ns
   DATA Optmizer_ne

   DATA nCurrentFetch   AS NUMERIC INIT SR_FetchSize()
   DATA nSkipCount      AS NUMERIC INIT 0
   DATA nLastRecordAded AS NUMERIC INIT -1
   DATA nLastRefresh    AS NUMERIC INIT 0
   DATA hnRecno         AS NUMERIC INIT 0
   DATA hnDeleted       AS NUMERIC INIT 0

   DATA cLastMove       AS CHARACTER INIT ""
   DATA cLastComm       AS CHARACTER INIT ""

   DATA lStable        AS LOGICAL INIT .T.
   DATA lOrderValid    AS LOGICAL INIT .F.
   DATA lTableLocked   AS LOGICAL INIT .F.
   DATA lHistoric      AS LOGICAL INIT .F.
   DATA lHistEnable    AS LOGICAL INIT .T.
   DATA lNoData        AS LOGICAL INIT .F.
   DATA lEmptyTable    AS LOGICAL INIT .F.
   DATA lVers          AS LOGICAL INIT .T.
   DATA lDisableFlts   AS LOGICAL INIT .F.
   DATA lSharedLock    AS LOGICAL INIT .F.
   DATA lOpened        AS LOGICAL INIT .T.
   DATA lCreating      AS LOGICAL INIT .F.
   DATA lQuickAppend   AS LOGICAL INIT .F.
   DATA lUseSequences  AS LOGICAL INIT .T.

   DATA lCollectingBehavior  AS LOGICAL INIT .T.
   DATA lAllColumnsSelected  AS LOGICAL INIT .F.

   DATA nTCCompat      AS NUMERIC INIT 0      // TopConnect compatibility mode

   DATA nSequencePerTable  AS NUMERIC INIT SEQ_NOTDEFINED

   DATA bScope    AS CODEBLOCK INIT {||.T.}
   DATA bFilter   AS CODEBLOCK INIT {||.T.}

   DATA oSql      AS OBJECT

   DATA cFileName
   DATA aFields
   DATA aIniFields
   DATA aNames
   DATA aNamesLower
   DATA nPosColPK
   DATA cAlias
   DATA aFilters
   DATA nFields
   DATA CurrDate
   DATA cFltUsr
   DATA cFilter
   DATA nLogMode
   DATA lCanSel
   DATA lCanUpd
   DATA lCanIns
   DATA lCanDel
   DATA nRelacType
   DATA lISAM
   DATA cCustomSQL
   DATA nLastRec
   DATA lGoTopOnFirstInteract
   DATA aLastOrdCond

   DATA lFetchAll AS LOGICAL INIT .F.
   DATA aFetch    AS ARRAY   INIT {}

   DATA cDel
   DATA cUpd
   DATA cIns
   DATA nPosDtHist
   DATA dNextDt                              // Date value for next INSERT with Historic

   DATA aPosition
   DATA aQuoted
   DATA aDat
   DATA aSeekXF   AS ARRAY INIT {}          // client side transforms for seek found() check (expression indexes)
   DATA nPartialDateSeek

   // For Self recno filter
   Data aRecnoFilter AS ARRAY INIT {}

   // SQL Methods

   METHOD ResetStatistics() INLINE (::nCurrentFetch := SR_FetchSize(), ::aInfo[SR_AINFO_SKIPCOUNT] := 0, ::cLastMove := "OPEN")
//    METHOD GetNextRecordNumber()

//    METHOD IniFields(lReSelect, lLoadCache, aInfo)
//    METHOD Refresh(lGoCold)
//    METHOD GetBuffer(lClean, nCache)
//    METHOD SolveSQLFilters(cAliasSQL)
//    METHOD SolveRestrictors()
//    METHOD Default()
//    METHOD UpdateCache(aResultSet)
//    METHOD lCanICommitNow()
//    METHOD WriteBuffer(lInsert, aBuffer)
//    METHOD QuotedNull(uData, trim, nLen, nDec, nTargetDB, lNull, lMemo)
//    METHOD Quoted(uData, trim, nLen, nDec, nTargetDB, lSynthetic)
//    METHOD CheckCache(oWorkArea)
//    METHOD WhereEqual()
   METHOD RuntimeErr(cOperation, cErr, nOSCode, nGenCode, SubCode)
//    METHOD Normalize(nDirection)
//    METHOD SkipRawCache(nToSkip)
//    METHOD Stabilize()
//    METHOD FirstFetch(nDirection)
//    METHOD OrderBy(nOrder, lAscend, lRec)
//    METHOD ReadPage(nDirection, lWasDel)
//    METHOD WhereMajor()       // Retrieves an SQL/WHERE Major or equal the currente record
//    METHOD WhereMinor()       // Retrieves an SQL/WHERE Minor or equal the currente record
//    //METHOD WhereVMajor()       // Retrieves an SQL/WHERE Major or equal the currente record (Synthetic Virtual Index)
//    METHOD WhereVMajor(cQot)
//    //METHOD WhereVMinor()       // Retrieves an SQL/WHERE Minor or equal the currente record (Synthetic Virtual Index)
//    METHOD WhereVMinor(cQot)
//    //METHOD WherePgsMajor(aQuotedCols)    // Retrieves an SQL/WHERE Major or equal the currente record
//    METHOD WherePgsMajor(aQuotedCols, lPartialSeek)
//    METHOD WherePgsMinor(aQuotedCols)    // Retrieves an SQL/WHERE Minor or equal the currente record
//    // METHOD sqlKeyCompare(uKey)                       C level implemented - reads from ::aInfo
//    METHOD ParseIndexColInfo(cSQL)
   METHOD HasFilters()
//    METHOD ParseForClause(cFor)
//    METHOD OrdSetForClause(cFor, cForxBase)
   METHOD SetColPK(cColName)
//    METHOD ConvType(cData, cType, lPartialSeek, nThis, lLike)

//    METHOD LoadRegisteredTags()

//    METHOD LockTable(lCheck4ExcLock, lFLock) //METHOD LockTable(lCheck)
//    METHOD UnlockTable(lClosing) //METHOD UnlockTable()

   METHOD FCount() INLINE ::nFields
   METHOD SetNextDt(d) INLINE ::dNextDt := d
   METHOD SetQuickAppend(l)

   // Table maintanance stuff

//    METHOD AlterColumns(aCreate, lDisplayErrorMessage, lBakcup)
//    //This is an new method for direct alter column
//    METHOD AlterColumnsDirect(aCreate, lDisplayErrorMessage, lBakcup, aRemove)
//    METHOD DropColumn(cColumn, lDisplayErrorMessage, lRemoveFromWA)
//    METHOD DropColRules(cColumn, lDisplayErrorMessage, aDeletedIndexes)
//    METHOD AddRuleNotNull(cColumn)
//    METHOD DropRuleNotNull(cColumn)

//    METHOD DropConstraint(cTable, cConstraintName, lFKs, cConstrType)
//    METHOD CreateConstraint(cSourceTable, aSourceColumns, cTargetTable, aTargetColumns, cConstraintName)

   // Historic functionality specific methods

//    //METHOD HistExpression(cAlias, cAlias)
//    METHOD HistExpression(n, cAlias)
   METHOD DisableHistoric()
   METHOD EnableHistoric()
   METHOD SetCurrDate(d) INLINE IIf(d == NIL, ::CurrDate, ::CurrDate := d)
//
//    METHOD LineCount(lMsg) //METHOD LineCount()
//    METHOD CreateOrclFunctions(cOwner, cFileName)
//
//    METHOD sqlOpenAllIndexes()
//    METHOD IncludeAllMethods()

   // Workarea methods reflexion

   // METHOD sqlBof                       C level implemented - reads from ::aInfo
   // METHOD sqlEof                       C level implemented - reads from ::aInfo
   // METHOD qlFound                      C level implemented - reads from ::aInfo
//    METHOD sqlGoBottom()
//    METHOD sqlGoPhantom()
//    METHOD sqlGoTo(uRecord, lNoOptimize)
   // METHOD sqlGoToId                    C level implemented - maps to sqlGoTo()
//    METHOD sqlGoTop()
//    METHOD sqlSeek(uKey, lSoft, lLast)
   // METHOD sqlSkip                      C level implemented
   // METHOD sqlSkipFilter                Superclass does the job
   // METHOD sqlSkipRaw                   C level implemented
   // METHOD sqlAddField                  Superclass does the job
   // METHOD sqlAppend()                  C level implemented
   // METHOD sqlCreateFields              Superclass does the job
//    METHOD sqlDeleteRec()
   // METHOD sqlDeleted                   C level implemented - reads from ::aInfo
   // METHOD sqlFieldCount                C level implemented - reads from ::aInfo
   // METHOD sqlFieldDisplay              Superclass does the job
   // METHOD sqlFieldInfo                 Superclass does the job
   // METHOD sqlFieldName                 Superclass does the job
//    METHOD sqlFlush()
   // METHOD sqlGetRec                    Superclass does the job
//    METHOD sqlGetValue(nField)
   // METHOD sqlGetVarLen                 C level implemented - reads from aLocalBuffer
//    METHOD sqlGoCold()                     // NOT called from SQLRDD1.C
   // METHOD sqlGoHot                     C level implemented - writes to ::aInfo
   // METHOD sqlPutRec                    Superclass does the job
   // METHOD sqlPutValue                  C level implemented - writes to aLocalBuffer
//    METHOD sqlRecall()
   // METHOD sqlRecCount                  C level implemented - reads from ::aInfo
   // METHOD sqlRecInfo                   Superclass does the job
   // METHOD sqlRecNo                     C level implemented - reads from ::aInfo
   // METHOD sqlSetFieldExtent            Superclass does the job
   // METHOD sqlAlias                     Superclass does the job
//    METHOD sqlClose()
//    METHOD sqlCreate(aStruct, cFileName, cAlias, nArea)
   // METHOD sqlInfo                      C level implemented - reads from ::aInfo
   // METHOD sqlNewArea                   Superclass does the job
   // METHOD sqlOpenArea(cFileName, nArea, lShared, lReadOnly, cAlias) // the constructor
//    METHOD sqlOpenArea(cFileName, nArea, lShared, lReadOnly, cAlias, nDBConnection)
   // METHOD sqlRelease                   Superclass does the job
   // METHOD sqlStructSize                C level implemented
   // METHOD sqlSysName                   C level implemented
   // METHOD sqlEval                      Superclass does the job
//    METHOD sqlPack()
   // METHOD sqlPackRec                   Superclass does the job
   // METHOD sqlSort                      Superclass does the job - UNSUPPORTED
   // METHOD sqlTrans                     Superclass does the job
   // METHOD sqlTransRec                  Superclass does the job
//    METHOD sqlZap()
   // METHOD sqlChildEnd                  C level implemented
   // METHOD sqlChildStart                C level implemented
   // METHOD sqlChildSync                 C level implemented
   // METHOD sqlSyncChildren              C level implemented
   // METHOD sqlClearRel                  C level implemented
   // METHOD sqlForceRel                  C level implemented
   // METHOD sqlRelArea                   Superclass does the job
   // METHOD sqlRelEval                   Superclass does the job
   // METHOD sqlRelText                   Superclass does the job
   // METHOD sqlSetRel                    C level implemented
//    METHOD sqlOrderListAdd(cBagName, cTag)
   METHOD sqlOrderListClear()
   // METHOD sqlOrderListDelete           Superclass does the job
   METHOD sqlOrderListFocus(uOrder, cBag)
   METHOD sqlOrderListNum(uOrder)       // Used by sqlOrderInfo
   // METHOD sqlOrderListRebuild          Superclass does the job - UNSUPPORTED
   METHOD sqlOrderCondition(cFor, cWhile, nStart, nNext, uRecord, lRest, lDesc)
//    METHOD sqlOrderCreate(cIndexName, cColumns, cTag, cConstraintName, cTargetTable, aTargetColumns, lEnable)
   METHOD sqlOrderDestroy(uOrder, cBag)
   // METHOD sqlOrderInfo                 C level implemented - reads from ::aInfo and ::aIndex
//    METHOD sqlClearFilter()
   // METHOD sqlClearLocate               Superclass does the job
//    METHOD sqlClearScope()
   // METHOD sqlCountScope                Superclass does the job
   METHOD sqlFilterText()
   // METHOD sqlScopeInfo                 C level implemented
//    METHOD sqlSetFilter(cFilter)
   // METHOD sqlSetLocate                 Superclass does the job
//    METHOD sqlSetScope(nType, uValue)
   // METHOD sqlSkipScope                 Superclass does the job
   // METHOD sqlCompile                   Superclass does the job
   // METHOD sqlError                     Superclass does the job
   // METHOD sqlEvalBlock                 Superclass does the job
   // METHOD sqlRawLock                   Superclass does the job
//    METHOD sqlLock(nType, uRecord)
//    METHOD sqlUnLock(uRecord)
   // METHOD sqlCloseMemFile              Superclass does the job - UNSUPPORTED
   // METHOD sqlCreateMemFile             Superclass does the job - UNSUPPORTED
   // METHOD sqlGetValueFile              Superclass does the job - UNSUPPORTED
   // METHOD sqlOpenMemFile               Superclass does the job - UNSUPPORTED
   // METHOD sqlPutValueFile              Superclass does the job - UNSUPPORTED
   // METHOD sqlReadDBHeader              Superclass does the job - UNSUPPORTED
   // METHOD sqlWriteDBHeader             Superclass does the job - UNSUPPORTED
   // METHOD sqlExit                      Superclass does the job
   METHOD sqlDrop(cFileName)
   METHOD sqlExists(cFileName)
   // METHOD sqlWhoCares                  Superclass does the job

//    METHOD SetBOF()
//    METHOD sqlKeyCount(lFilters)
   METHOD sqlRecSize()
//    METHOD GetSyntheticVirtualExpr(aExpr, cAlias)
//    METHOD GetSelectList()
   METHOD RecnoExpr()   // add recno filters
   // DESTRUCTOR WA_ENDED

ENDCLASS

//----------------------------------------------------------------------------//
// SR_BASE_WORKAREA class methods
//----------------------------------------------------------------------------//

// Procedure SR_WORKAREA:WA_ENDED
//
//    ? "Cleanup:", "WORKAREA", ::cFileName
//
// Return

//----------------------------------------------------------------------------//

METHOD SR_BASE_WORKAREA:RuntimeErr(cOperation, cErr, nOSCode, nGenCode, SubCode)

   Local oErr := ErrorNew()
   Local cDescr

   DEFAULT cOperation TO RddName()  // ::ClassName()
   DEFAULT nOSCode TO 0
   DEFAULT nGenCode TO 99
   DEFAULT SubCode TO Val(cOperation)

   IF SubCode > 0 .AND. SubCode <= SR_GetErrMessageMax()
      DEFAULT cErr TO SR_Msg(SubCode)
   ELSE
      DEFAULT cErr TO "RunTime Error"
   ENDIF

   cDescr := AllTrim(cErr)

   ::oSql:RollBack()

   oErr:genCode := nGenCode
   oErr:subCode := SubCode
   oErr:CanDefault := .F.
   oErr:Severity := ES_ERROR
   oErr:CanRetry := .T.
   oErr:CanSubstitute := .F.
   oErr:Description := cDescr + " - RollBack executed."
   oErr:subSystem := RddName()  // ::ClassName()
   oErr:operation := cOperation
   oErr:OsCode := nOSCode
   oErr:FileName := ::cFileName

   SR_LogFile("sqlerror.log", {cDescr})

   _SR_Throw(oErr)

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_BASE_WORKAREA:SetColPK(cColName)

   Local nPos := AScan(::aNames, {|x|x == Upper(cColName)})

   IF nPos > 0
      ::nPosCOlPK := nPos
      ::cColPK := Upper(cColName)
   ENDIF

Return ::cColPK

//----------------------------------------------------------------------------//

METHOD SR_BASE_WORKAREA:DisableHistoric()

   Local i

   ::lHistEnable := .F.
   For i := 1 To Len(::aIndex)
      ::aIndex[i, SR_AINDEX_ORDER_SKIP_UP] := NIL
      ::aIndex[i, SR_AINDEX_ORDER_SKIP_DOWN] := NIL
   Next i

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_BASE_WORKAREA:EnableHistoric()

   Local i

   ::lHistEnable := .T.
   For i := 1 To Len(::aIndex)
      ::aIndex[i, SR_AINDEX_ORDER_SKIP_UP] := NIL
      ::aIndex[i, SR_AINDEX_ORDER_SKIP_DOWN] := NIL
   Next i

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_BASE_WORKAREA:SetQuickAppend(l)

   Local lOld := ::lQuickAppend

   ::lQuickAppend := l

Return lOld

//----------------------------------------------------------------------------//

METHOD SR_BASE_WORKAREA:sqlOrderListClear()

   ::aInfo[SR_AINFO_FOUND] := .F.
   ASize(::aIndex, 0)
   ::cFor := ""
   ::aInfo[SR_AINFO_INDEXORD] := 0
   ::lStable := .T.
   ::lOrderValid := .F.

Return .T.

//----------------------------------------------------------------------------//

METHOD SR_BASE_WORKAREA:sqlFilterText()

   IF ::cFilter == NIL
      Return ""
   ENDIF

Return ::cFilter

//----------------------------------------------------------------------------//

METHOD SR_BASE_WORKAREA:sqlRecSize()

   Local i := 0
   Local aCol

   For Each aCol In ::aFields
      i += aCol[3]
   Next

Return i

//----------------------------------------------------------------------------//

METHOD SR_BASE_WORKAREA:RecnoExpr()

   Local cRet := ""
   Local aItem

   cRet +=  "( " +::cRecnoname  + " IN ( "
   For Each aItem In ::aRecnoFilter
      cRet += AllTrim(Str(aItem)) + ","
   Next
   cRet := SubStr(cRet, 1, Len(cRet) - 1) + " ) ) "

Return cRet

//----------------------------------------------------------------------------//

METHOD SR_BASE_WORKAREA:HasFilters()

   IF !Empty(::cFilter) .OR. !Empty(::cFltUsr) .OR. !Empty(::cFor) .OR. !Empty(::cScope) .OR. (::lHistoric .AND. ::lHistEnable)
      Return .T.
   ENDIF

Return .F.

//----------------------------------------------------------------------------//

METHOD SR_BASE_WORKAREA:sqlDrop(cFileName)

   IF SR_ExistTable(cFileName)
      SR_DropTable(cFileName)
   ELSEIF SR_ExistIndex(cFileName)
      SR_DropIndex(cFileName)
   ELSE
      Return .F.
   ENDIF

Return .T.

//----------------------------------------------------------------------------//

METHOD SR_BASE_WORKAREA:sqlExists(cFileName)
Return SR_File(cFileName)

//----------------------------------------------------------------------------//

METHOD SR_BASE_WORKAREA:sqlOrderListFocus(uOrder, cBag)

   Local nOrder := 0
   Local i
   Local aInd

   HB_SYMBOL_UNUSED(cBag)

   IF HB_IsChar(uOrder)      // TAG order
      nOrder := AScan(::aIndex, {|x|Upper(AllTrim(x[SR_AINDEX_ORDER_TAG])) == Upper(AllTrim(uOrder))})
      IF nOrder == 0 .OR. nOrder > Len(::aIndex)
         ::cFor := ""
         ::aInfo[SR_AINFO_INDEXORD] := 0
         ::RuntimeErr("19", SR_Msg(19) + SR_Val2Char(uOrder))
         Return 0 // error exit
      ENDIF
   ELSEIF HB_IsNumeric(uOrder)
      nOrder := uOrder
   ENDIF

   IF nOrder == ::aInfo[SR_AINFO_INDEXORD]
      Return nOrder
   ENDIF

   IF nOrder == 0 .OR. nOrder > Len(::aIndex)

      ::cFor := ""
      ::aInfo[SR_AINFO_INDEXORD] := 0

      IF nOrder > Len(::aIndex)
         ::RuntimeErr("19", SR_Msg(19) + AllTrim(SR_Val2Char(uOrder)) + ", " + ::cAlias)
      ENDIF

      ::aInfo[SR_AINFO_EOF_AT] := 0
      ::aInfo[SR_AINFO_BOF_AT] := 0

//      IF (!(::aInfo[SR_AINFO_EOF] .AND. ::aInfo[SR_AINFO_BOF])) .AND. !::aInfo[SR_AINFO_DELETED]
//         ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NCACHEBEGIN] := 1
//         ::aInfo[SR_AINFO_NPOSCACHE] := 1
//         ACopy(::aLocalBuffer, ::aCache[1])
//      ELSE
         ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NCACHEBEGIN] := 0
         ::aInfo[SR_AINFO_NPOSCACHE] := 0
//      ENDIF

      Return 0

   ENDIF

   ::cFor := ::aIndex[nOrder, SR_AINDEX_FOR_CLAUSE]

   IF !(nOrder == ::aInfo[SR_AINFO_INDEXORD] .AND. ::lStable)
      ::lStable := .F.
   ENDIF

   ::aInfo[SR_AINFO_INDEXORD] := nOrder
   ::aInfo[SR_AINFO_REVERSE_INDEX] := ::aIndex[nOrder, SR_AINDEX_DESCEND_INDEX_ORDER]
   ::lOrderValid := .T.
   ::aInfo[SR_AINFO_EOF_AT] := 0
   ::aInfo[SR_AINFO_BOF_AT] := 0

   IF (!(::aInfo[SR_AINFO_EOF] .AND. ::aInfo[SR_AINFO_BOF])) .AND. (!::aInfo[SR_AINFO_DELETED]) .AND. ::aInfo[SR_AINFO_NPOSCACHE] > 0
      ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NCACHEBEGIN] := 1
      ::aInfo[SR_AINFO_NPOSCACHE] := 1
      ACopy(::aLocalBuffer, ::aCache[1])
   ELSE
      ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NCACHEBEGIN] := 0
      ::aInfo[SR_AINFO_NPOSCACHE] := 0
   ENDIF

   aInd := ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS]
   For i := 1 To Len(aInd)
      ::aSelectList[aInd[i, 2]] := 1
   Next i

Return nOrder

//----------------------------------------------------------------------------//

METHOD SR_BASE_WORKAREA:sqlOrderDestroy(uOrder, cBag)

   Local nOrder := 0
   //Local i
   //Local aInd

   HB_SYMBOL_UNUSED(cBag)

   IF HB_IsChar(uOrder)      // TAG order
      nOrder := AScan(::aIndex, {|x|Upper(AllTrim(x[SR_AINDEX_ORDER_TAG])) == Upper(AllTrim(uOrder))})
      IF nOrder == 0 .OR. nOrder > Len(::aIndex)
         ::cFor := ""
         ::aInfo[SR_AINFO_INDEXORD] := 0
         ::RuntimeErr("19", SR_Msg(19) + SR_Val2Char(uOrder))
         Return 0
      ELSE
         SR_DropIndex(::aIndex[nOrder, SR_AINDEX_ORDER_TAG])
         hb_ADel(::aIndex, 12, .T.)
         Return 0
      ENDIF
   ELSEIF HB_IsNumeric(uOrder)
      nOrder := uOrder
      IF nOrder == 0 .OR. nOrder > Len(::aIndex)
         ::cFor := ""
         ::aInfo[SR_AINFO_INDEXORD] := 0
         ::RuntimeErr("19", SR_Msg(19) + SR_Val2Char(uOrder))
         Return 0
      ELSE
         SR_DropIndex(::aIndex[nOrder, SR_AINDEX_ORDER_TAG])
         hb_ADel(::aIndex, 12, .T.)
         Return 0
      ENDIF

   ENDIF

#if 0
   IF nOrder == 0 .OR. nOrder > Len(::aIndex)

      ::cFor := ""
      ::aInfo[SR_AINFO_INDEXORD] := 0

      IF nOrder > Len(::aIndex)
         ::RuntimeErr("19", SR_Msg(19) + AllTrim(SR_Val2Char(uOrder)) + ", " + ::cAlias)
      ENDIF

      ::aInfo[SR_AINFO_EOF_AT] := 0
      ::aInfo[SR_AINFO_BOF_AT] := 0

      // IF (!(::aInfo[SR_AINFO_EOF] .AND. ::aInfo[SR_AINFO_BOF])) .AND. !::aInfo[SR_AINFO_DELETED]
      //    ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NCACHEBEGIN] := 1
      //    ::aInfo[SR_AINFO_NPOSCACHE] := 1
      //    ACopy(::aLocalBuffer, ::aCache[1])
      // ELSE
         ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NCACHEBEGIN] := 0
         ::aInfo[SR_AINFO_NPOSCACHE] := 0
      // ENDIF

      Return 0

   ENDIF

   ::cFor := ::aIndex[nOrder, SR_AINDEX_FOR_CLAUSE]

   IF !(nOrder == ::aInfo[SR_AINFO_INDEXORD] .AND. ::lStable)
      ::lStable := .F.
   ENDIF

   ::aInfo[SR_AINFO_INDEXORD] := nOrder
   ::aInfo[SR_AINFO_REVERSE_INDEX] := ::aIndex[nOrder, SR_AINDEX_DESCEND_INDEX_ORDER]
   ::lOrderValid := .T.
   ::aInfo[SR_AINFO_EOF_AT] := 0
   ::aInfo[SR_AINFO_BOF_AT] := 0

   IF (!(::aInfo[SR_AINFO_EOF] .AND. ::aInfo[SR_AINFO_BOF])) .AND. (!::aInfo[SR_AINFO_DELETED]) .AND. ::aInfo[SR_AINFO_NPOSCACHE] > 0
      ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NCACHEBEGIN] := 1
      ::aInfo[SR_AINFO_NPOSCACHE] := 1
      ACopy(::aLocalBuffer, ::aCache[1])
   ELSE
      ::aInfo[SR_AINFO_NCACHEEND] := ::aInfo[SR_AINFO_NCACHEBEGIN] := 0
      ::aInfo[SR_AINFO_NPOSCACHE] := 0
   ENDIF

   aInd := ::aIndex[::aInfo[SR_AINFO_INDEXORD], SR_AINDEX_INDEX_FIELDS]
   For i := 1 To Len(aInd)
      ::aSelectList[aInd[i, 2]] := 1
   Next i
#endif

Return nOrder

//----------------------------------------------------------------------------//

METHOD SR_BASE_WORKAREA:sqlOrderListNum(uOrder)

   Local nOrder := 0

   HB_SYMBOL_UNUSED(nOrder)

   IF HB_IsChar(uOrder)      // TAG order
      nOrder := AScan(::aIndex, {|x|Upper(AllTrim(x[SR_AINDEX_ORDER_TAG])) == Upper(AllTrim(uOrder))})
      IF nOrder == 0 .OR. nOrder > Len(::aIndex)
         Return 0 // error exit
      ENDIF
   ELSEIF HB_IsNumeric(uOrder)
      nOrder := uOrder
   ELSE
      nOrder := ::aInfo[SR_AINFO_INDEXORD]
   ENDIF

   IF nOrder == 0 .OR. nOrder > Len(::aIndex)
      Return 0 // error exit
   ENDIF

Return nOrder

//----------------------------------------------------------------------------//

METHOD SR_BASE_WORKAREA:sqlOrderCondition(cFor, cWhile, nStart, nNext, uRecord, lRest, lDesc)

   ::aLastOrdCond := {cFor, cWhile, nStart, nNext, uRecord, lRest, lDesc}

Return NIL

//----------------------------------------------------------------------------//
// Functions
//----------------------------------------------------------------------------//

FUNCTION SR_ParseFileName(cInd)

   Local i
   Local cRet := ""

   For i := Len(cInd) To 1 Step -1
      IF SubStr(cInd, i, 1) == "."
         cRet := ""
         Loop
      ENDIF
      IF SubStr(cInd, i, 1) $ "\/:"
         Exit
      ENDIF
      cRet := SubStr(cInd, i, 1) + cRet
   Next i

Return AllTrim(cRet)

FUNCTION SR_CleanTabInfoCache()

   Local oCnn := SR_GetConnection()

   IF HB_IsObject(oCnn)
      oCnn:aTableInfo := {=>}
   ENDIF

Return NIL

//----------------------------------------------------------------------------//
// Get/Set s_lUseXmlField
//----------------------------------------------------------------------------//

FUNCTION SR_getUseXmlField()
Return s_lUseXmlField

FUNCTION SR_SetUseXmlField(l)
   s_lUseXmlField := l
Return NIL

//----------------------------------------------------------------------------//
// Get/Set s_lUseJSONField
//----------------------------------------------------------------------------//

FUNCTION SR_getUseJSON()
Return s_lUseJSONField

FUNCTION SR_SetUseJSON(l)
   s_lUseJSONField := l
Return NIL

//----------------------------------------------------------------------------//
// Get/Set s_lGoTopOnFirstInteract
//----------------------------------------------------------------------------//

FUNCTION SR_GetlGoTopOnFirstInteract()
Return s_lGoTopOnFirstInteract

FUNCTION SR_SetlGoTopOnFirstInteract(l)

   Local lOld := s_lGoTopOnFirstInteract

   IF l != NIL
      s_lGoTopOnFirstInteract := l
   ENDIF

Return lOld

//----------------------------------------------------------------------------//
// Get/Set s_lUseDTHISTAuto
//----------------------------------------------------------------------------//

FUNCTION SR_GetlUseDTHISTAuto()
Return s_lUseDTHISTAuto

FUNCTION SR_SetUseDTHISTAuto(l)

   Local lOld := s_lUseDTHISTAuto

   IF l != NIL
      s_lUseDTHISTAuto := l
   ENDIF

Return lOld

//----------------------------------------------------------------------------//
// Get/Set s_nLineCountResult
//----------------------------------------------------------------------------//

FUNCTION SR_GetnLineCountResult()
Return s_nLineCountResult

FUNCTION SR_SetnLineCountResult(l)

   Local lOld := s_nLineCountResult

   IF l != NIL
      s_nLineCountResult := l
   ENDIF

Return lOld

//----------------------------------------------------------------------------//
// Get/Set s_cGlobalOwner
//----------------------------------------------------------------------------//

FUNCTION SR_GetGlobalOwner()
Return s_cGlobalOwner

FUNCTION SR_SetGlobalOwner(cOwner)

   Local cOld := s_cGlobalOwner
   Local oSql

   IF cOwner != NIL
      s_cGlobalOwner := cOwner
   ELSE
      IF Empty(s_cGlobalOwner)
         oSql := SR_GetCnn()
         IF HB_IsObject(oSql) .AND. (!Empty(oSql:cOwner))
            Return oSql:cOwner
         ENDIF
      ENDIF
   ENDIF

Return cOld

//----------------------------------------------------------------------------//
// Get/Set s_cMySqlMemoDataType (TODO: used only by MySQL/MariaDB)
//----------------------------------------------------------------------------//

FUNCTION SR_GetMySQLMemoDataType()
Return s_cMySqlMemoDataType

FUNCTION SR_SetMySQLMemoDataType(cOpt)

   Local cOld := s_cMySqlMemoDataType

   IF cOpt != NIL
      s_cMySqlMemoDataType := cOpt
   ENDIF

Return cOld

//----------------------------------------------------------------------------//
// Get/Set s_cMySqlNumericDataType (TODO: used only by MySQL/MariaDB)
//----------------------------------------------------------------------------//

FUNCTION SR_GetMySQLNumericDataType()
Return s_cMySqlNumericDataType

FUNCTION SR_SetMySQLNumericDataType(cOpt)

   Local cOld := s_cMySqlNumericDataType

   IF cOpt != NIL
      s_cMySqlNumericDataType := cOpt
   ENDIF

Return cOld

//----------------------------------------------------------------------------//
// Get/Set s_lUseDBCatalogs
//----------------------------------------------------------------------------//

FUNCTION SR_GetlUseDBCatalogs()
Return s_lUseDBCatalogs

FUNCTION SR_SetlUseDBCatalogs(lSet)

   Local lOld := s_lUseDBCatalogs

   IF lSet != NIL
      s_lUseDBCatalogs := lSet
   ENDIF

Return lOld

//----------------------------------------------------------------------------//
// Get/Set s_lAllowRelationsInIndx
//----------------------------------------------------------------------------//

FUNCTION SR_GetlAllowRelationsInIndx()
Return s_lAllowRelationsInIndx

FUNCTION SR_SetAllowRelationsInIndx(lSet)

   Local lOld := s_lAllowRelationsInIndx

   IF lSet != NIL
      s_lAllowRelationsInIndx := lSet
   ENDIF

Return lOld

//----------------------------------------------------------------------------//
// Get/Set s_lOracleSyntheticVirtual (TODO: used only by Oracle)
//----------------------------------------------------------------------------//

FUNCTION SR_GetOracleSyntheticVirtual()
Return s_lOracleSyntheticVirtual

FUNCTION SR_SetOracleSyntheticVirtual(l)

   s_lOracleSyntheticVirtual := l

Return NIL

//----------------------------------------------------------------------------//

FUNCTION SR_UseSequences(oCnn)

   DEFAULT oCnn TO SR_GetConnection()

   IF HB_IsObject(oCnn)
      Return oCnn:lUseSequences
   ENDIF

Return .T.

//----------------------------------------------------------------------------//

FUNCTION SR_SetUseSequences(lOpt, oCnn)

   Local lOld := .T.

   DEFAULT oCnn TO SR_GetConnection()

   IF HB_IsObject(oCnn)
      lOld := oCnn:lUseSequences
      oCnn:lUseSequences := lOpt
   ENDIF

Return lOld

//----------------------------------------------------------------------------//

FUNCTION SR_Serialize1(uVal)

   Local cMemo := SR_STRTOHEX(HB_Serialize(uVal))

Return SR_SQL_SERIALIZED_SIGNATURE + Str(Len(cMemo), 10) + cMemo

//----------------------------------------------------------------------------//

REQUEST SR_FROMXML
REQUEST SR_arraytoXml
REQUEST SR_DESERIALIZE

//----------------------------------------------------------------------------//
