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

#include <hbclass.ch>
#include "sqlrdd.ch"

//----------------------------------------------------------------------------//
// CLASS SR_RelationBase
//----------------------------------------------------------------------------//

CLASS SR_RelationBase

   EXPORTED:
   DATA oWorkarea1

   EXPORTED:
   DATA oWorkarea2

ENDCLASS

//----------------------------------------------------------------------------//
// CLASS SR_IndirectRelation FROM SR_RelationBase
//----------------------------------------------------------------------------//

CLASS SR_IndirectRelation FROM SR_RelationBase

   EXPORTED:
   DATA aDirectRelations INIT {}

   EXPORTED:
   ACCESS oWorkarea1 INLINE ::aDirectRelations[1]:oWorkarea1

   EXPORTED:
   ACCESS oWorkarea2 INLINE atail(::aDirectRelations):oWorkarea2

ENDCLASS

//----------------------------------------------------------------------------//
// CLASS SR_DirectRelation FROM SR_RelationBase
//----------------------------------------------------------------------------//

CLASS SR_DirectRelation FROM SR_RelationBase

   EXPORTED:
   DATA oClipperExpression READONLY

   EXPORTED:
   METHOD new(pWorkarea1, pWorkarea2, pExpression)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_DirectRelation:new(pWorkarea1, pWorkarea2, pExpression)

   IF HB_IsChar(pWorkarea1)
      ::oWorkarea1 := SR_oGetWorkarea(pWorkarea1)
   ELSE
      ::oWorkarea1 := pWorkarea1
   ENDIF
   IF HB_IsChar(pWorkarea2)
      ::oWorkarea2 := SR_oGetWorkarea(pWorkarea2)
   ELSE
      ::oWorkarea2 := pWorkarea2
   ENDIF

   ::oClipperExpression := SR_ClipperExpression():new(::oWorkarea1:cAlias, pExpression, .T.)

Return SELF

//----------------------------------------------------------------------------//
// CLASS SR_RelationFactory
//----------------------------------------------------------------------------//

CLASS SR_RelationFactory

   EXPORTED:
   METHOD NewDirectRelation(pWorkarea1, pWorkarea2, pExpression) INLINE SR_DirectRelation():new(pWorkarea1, pWorkarea2, pExpression)

   EXPORTED:
   METHOD new()

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_RelationFactory:new()

   Static instance

   IF instance == NIL
      instance := SELF
   ENDIF

Return instance

//----------------------------------------------------------------------------//
// CLASS SR_RelationManager
//----------------------------------------------------------------------------//

CLASS SR_RelationManager

   HIDDEN:
   DATA oInternDictionary INIT SR_Dictionary():new()

   HIDDEN:
   DATA aDirectRelations INIT {}

   EXPORTED:
   METHOD AddRelation(oFactory, pAlias1, pAlias2, pExpression)

   EXPORTED:
   METHOD GetRelations(cAlias1, cAlias2)

   EXPORTED:
   METHOD Clear(cAlias)

   HIDDEN:
   METHOD BuildRelations(oIndirectRelation, cAlias1, cAlias2)

   EXPORTED:
   METHOD new()

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_RelationManager:new()

   Static instance

   IF instance == NIL
      instance := SELF
   ENDIF

Return instance

//----------------------------------------------------------------------------//

METHOD SR_RelationManager:Clear(cAlias)

   ::oInternDictionary:Clear()
   RemoveAll(::aDirectRelations, {|y|Lower(y:oWorkarea1:cAlias) == Lower(cAlias)})

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_RelationManager:AddRelation(oFactory, pAlias1, pAlias2, pExpression)

   Local cAlias1 := Upper(pAlias1)
   Local cAlias2 := Upper(pAlias2)
   Local n := AScan(::aDirectRelations, {|x|Upper(x:oWorkarea1:cAlias) == cAlias1 .AND. Upper(x:oWorkarea2:cAlias) == cAlias2})
   Local oNewRelation := oFactory:NewDirectRelation(cAlias1, cAlias2, pExpression)

   IF n > 0
      ::aDirectRelations[n] := oNewRelation
   ELSE
      AAdd(::aDirectRelations, oNewRelation)
   ENDIF
   ::oInternDictionary:Clear()

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_RelationManager:GetRelations(cAlias1, cAlias2)

   Local result := {}
   Local r
   Local i
   Local oDirectRelation
   Local dico2

   cAlias1 := Upper(cAlias1)
   cAlias2 := Upper(cAlias2)

   IF ::oInternDictionary:lContainsKey(cAlias1) .AND. (dico2 := ::oInternDictionary:xValue(cAlias1)):lContainsKey(cAlias2)
      result := ::oInternDictionary:xValue(cAlias1):xValue(cAlias2)
   ELSE
      For i := 1 To Len(::aDirectRelations)
         oDirectRelation := ::aDirectRelations[i]
         IF cAlias1 == Upper(oDirectRelation:oWorkarea1:cAlias)
            IF cAlias2 == Upper(oDirectRelation:oWorkarea2:cAlias)
               AAdd(result, oDirectRelation)
            ELSE
               r := SR_IndirectRelation():new()
               AAdd(r:aDirectRelations, oDirectRelation)
               SR_aAddRange(result, ::BuildRelations(r, oDirectRelation:oWorkarea2:cAlias, cAlias2))
            ENDIF
         ENDIF
      Next i
      IF dico2 == NIL
         dico2 := SR_Dictionary():new()
         dico2:aadd(cAlias2, result)
         ::oInternDictionary:aadd(cAlias1, dico2 , 3)
      ELSE
         dico2:aadd(cAlias2, result)
      ENDIF
   ENDIF

Return result

//----------------------------------------------------------------------------//

METHOD SR_RelationManager:BuildRelations(oIndirectRelation, cAlias1, cAlias2)

   Local result := {}
   Local r
   Local i
   Local j
   Local oDirectRelation

   cAlias1 := Upper(cAlias1)
   cAlias2 := Upper(cAlias2)

   For i := 1 To Len(::aDirectRelations)
      oDirectRelation := ::aDirectRelations[i]
      IF cAlias1 == Upper(oDirectRelation:oWorkarea1:cAlias)
         oDirectRelation := ::aDirectRelations[i]
         r := SR_IndirectRelation():new()
         For j := 1 To Len(oIndirectRelation:aDirectRelations)
             AAdd(r:aDirectRelations, oIndirectRelation:aDirectRelations[j])
         Next j

         AAdd(r:aDirectRelations, oDirectRelation)

         IF oDirectRelation:oWorkarea2:cAlias == cAlias2
            AAdd(result, r)
         ELSE
            SR_aAddRange(result, ::BuildRelations(r, oDirectRelation:oWorkarea2:cAlias, cAlias2))
         ENDIF
      ENDIF
   Next i

Return result

//----------------------------------------------------------------------------//
// CLASS SR_DbIndex
//----------------------------------------------------------------------------//

CLASS SR_DbIndex

   HIDDEN:
   DATA _aInfos

   HIDDEN:
   DATA _cName

   EXPORTED:
   ACCESS cName INLINE ::_cName

   HIDDEN:
   DATA _lIsSynthetic

   EXPORTED:
   ACCESS lIsSynthetic

   HIDDEN:
   DATA _aDbFields

   EXPORTED:
   ACCESS aDbFields

   EXPORTED:
   DATA oClipperExpression READONLY

   HIDDEN:
   DATA _nLength

   EXPORTED:
   ACCESS nLength

   EXPORTED:
   DATA oWorkarea

   EXPORTED:
   METHOD new(pWorkarea, pName)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_DbIndex:new(pWorkarea, pName)

   IF HB_IsChar(pWorkarea)
      ::oWorkarea := SR_oGetWorkarea(pWorkarea)
   ELSE
      ::oWorkarea := pWorkarea
   ENDIF
   ::_cName := Upper(pName)
   ::_aInfos := SR_aWhere(pWorkarea:aIndex, {|x|x[10] == ::_cName})[1]
   ::oClipperExpression := SR_ClipperExpression():new(::oWorkarea:cAlias, ::_aInfos[4], ::lIsSynthetic)

Return SELF

//----------------------------------------------------------------------------//

METHOD SR_DbIndex:lIsSynthetic()

   IF ::_lIsSynthetic == NIL
      ::_lIsSynthetic := (::_aInfos[9] == "")
   ENDIF

Return ::_lIsSynthetic

//----------------------------------------------------------------------------//

METHOD SR_DbIndex:aDbFields()

   Local i

   IF ::_aDbFields == NIL
      ::_aDbFields := {}
      IF ::lIsSynthetic()
         // ::oClipperExpression:nLength will evaluate the index expression which is a bit slow. It would be nice to have access to the legnth of a synthetic index.
         AAdd(::_aDbFields, SR_DbField():new(HB_RegExAtX(".*\[(.*?)\]", ::_aInfos[1], .F.)[2, 1], "C", ::oClipperExpression:nLength)) //the way to get the name of the field that contains the synthetic index isn't very clean... We also suppose that the synthtic index has a fix length
      ELSE
         For i := 1 To Len(::_aInfos[3]) - 1 // not SR_RECNO
            AAdd(::_aDbFields, ::oWorkarea:GetFieldByName(::_aInfos[3][i][1]))
         Next i
      ENDIF
   ENDIF

Return ::_aDbFields

//----------------------------------------------------------------------------//

METHOD SR_DbIndex:nLength()

   Local item

   IF ::_nLength == NIL
      ::_nLength := 0
      For Each item In ::aDbFields
         ::_nLength += item:nLength
      Next
   ENDIF

Return ::_nLength

//----------------------------------------------------------------------------//
// CLASS SR_DbField
//----------------------------------------------------------------------------//

CLASS SR_DbField

   EXPORTED:
   DATA cName READONLY

   EXPORTED:
   DATA cType READONLY

   EXPORTED:
   DATA nLength READONLY

   EXPORTED:
   METHOD new(pName, pType, pLength)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_DbField:new(pName, pType, pLength)

   ::cName := pName
   ::cType := pType
   ::nLength := pLength

Return SELF

//----------------------------------------------------------------------------//
// CLASS SR_ClipperExpression
//----------------------------------------------------------------------------//

CLASS SR_ClipperExpression

   EXPORTED:
   DATA lIgnoreRelations

   EXPORTED:
   DATA cContext READONLY

   EXPORTED:
   DATA cValue READONLY

   HIDDEN:
   DATA _cEvaluation

   HIDDEN:
   METHOD cEvaluation

   HIDDEN:
   DATA _cType

   EXPORTED:
   ACCESS cType

   HIDDEN:
   DATA _nLength

   EXPORTED:
   ACCESS nLength

   EXPORTED:
   METHOD Evaluate(lIgnoreRelations)

   EXPORTED:
   METHOD new(pContext, pValue, pIgnoreRelations)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_ClipperExpression:new(pContext, pValue, pIgnoreRelations)

   ::cContext := pContext
   ::cValue := pValue
   ::lIgnoreRelations := PCount() == 3 .AND. pIgnoreRelations

Return SELF

//----------------------------------------------------------------------------//

METHOD SR_ClipperExpression:cEvaluation()

   IF ::_cEvaluation == NIL
      ::_cEvaluation := cstr(::Evaluate(::lIgnoreRelations))
   ENDIF

Return NIL

//----------------------------------------------------------------------------//

METHOD SR_ClipperExpression:Evaluate(lIgnoreRelations)

   Local nSeconds
   Local save_slct
   Local Result
   Local oErr

   // can be very slow with relations...
   nseconds := Seconds()

#ifdef __XHARBOUR__
   TRY
      IF PCount() == 1 .AND. lIgnoreRelations
         save_slct := Select()
         SR_SelectFirstAreaNotInUse()
         USE &(SR_oGetWorkarea(::cContext):cFileName) VIA "SQLRDD" ALIAS "AliasWithoutRelation"
         result := &(::cValue)
         CLOSE ("AliasWithoutRelation")
         Select(save_slct)
      ELSE
         result := &(::cContext)->(&(::cValue))
      ENDIF
   CATCH oErr
      oErr:description += ";The value unseccessfully evaluated was : " + ::cValue   + ";"
      throw(oErr)
   END
#else
   BEGIN SEQUENCE WITH __BreakBlock()
      IF PCount() == 1 .AND. lIgnoreRelations
         save_slct := Select()
         SR_SelectFirstAreaNotInUse()
         USE &(SR_oGetWorkarea(::cContext):cFileName) VIA "SQLRDD" ALIAS "AliasWithoutRelation"
         result := &(::cValue)
         CLOSE ("AliasWithoutRelation")
         Select(save_slct)
      ELSE
         result := &(::cContext)->(&(::cValue))
      ENDIF
   RECOVER USING oErr
      oErr:description += ";The value unseccessfully evaluated was : " + ::cValue   + ";"
      _SR_Throw(oErr)
   END SEQUENCE
#endif

   HB_SYMBOL_UNUSED(nseconds)

Return result

//----------------------------------------------------------------------------//

METHOD SR_ClipperExpression:cType()

   IF ::_cType == NIL
      ::_cType := ValType(::cEvaluation())
   ENDIF

Return ::_cType

//----------------------------------------------------------------------------//

METHOD SR_ClipperExpression:nLength()

   IF ::_nLength == NIL
      ::_nLength := Len(::cEvaluation())
   ENDIF

Return ::_nLength

//----------------------------------------------------------------------------//
// FUNCTIONS
//----------------------------------------------------------------------------//

FUNCTION SR_NewDbSetRelation(cAlias, bRelation, cRelation, lScoped)

   DbSetRelation(cAlias, bRelation, cRelation, lScoped)
   SR_RelationManager():new():AddRelation(SR_EnchancedRelationFactory():new(), Alias(), cAlias, cRelation)

Return NIL

//----------------------------------------------------------------------------//

FUNCTION SR_NewdbClearRelation()

   dbClearRelation()
   SR_RelationManager():new():Clear(Alias())

Return NIL

//----------------------------------------------------------------------------//

FUNCTION SR_Newdbclearfilter()

   dbclearfilter()
   SR_oGetWorkarea(Alias()):cFilterExpression := ""

Return NIL

//----------------------------------------------------------------------------//

FUNCTION SR_oGetWorkarea(cAlias)

   Local result
   Local oErr

#ifdef __XHARBOUR__
   TRY
      result := &cAlias->(dbInfo(DBI_INTERNAL_OBJECT))
   CATCH oErr
      oErr:Description += " (cAlias: " + cstr(cAlias) + ")"
      throw(oErr)
   END
#else
   BEGIN SEQUENCE WITH __BreakBlock()
      result := &cAlias->(dbInfo(DBI_INTERNAL_OBJECT))
   RECOVER USING oErr
      oErr:Description += " (cAlias: " + cstr(cAlias) + ")"
      _SR_Throw(oErr)
   END SEQUENCE
#endif

Return result

//----------------------------------------------------------------------------//

Procedure SR_SelectFirstAreaNotInUse()

   Local nArea

   For nArea := 1 To 65534
      IF Empty(Alias(nArea))
         DBSelectArea(nArea)
         Exit
      ENDIF
   Next

Return

//----------------------------------------------------------------------------//

#if 0
FUNCTION ExtendWorkarea() // TODO: requires xhbcls.ch (to be deleted)

   EXTEND CLASS SR_WORKAREA WITH DATA aIndexes
   EXTEND CLASS SR_WORKAREA WITH METHOD GetIndexes
   EXTEND CLASS SR_WORKAREA WITH METHOD GetControllingIndex

   EXTEND CLASS SR_WORKAREA WITH DATA aDbFields
   EXTEND CLASS SR_WORKAREA WITH METHOD GetFields
   EXTEND CLASS SR_WORKAREA WITH METHOD GetFieldByName

   EXTEND CLASS SR_WORKAREA WITH DATA cFilterExpression

   OVERRIDE METHOD ParseForClause IN CLASS SR_WORKAREA WITH NewParseForClause

Return NIL
#endif

//----------------------------------------------------------------------------//

FUNCTION SR_ExtendWorkarea() // do not requires xhbcls.ch

   __clsAddMsg(SR_WORKAREA():classH, "aIndexes", __cls_IncData(SR_WORKAREA():classH), 32 + 1, NIL,)
   __clsAddMsg(SR_WORKAREA():classH, "GetIndexes", @SR_GetIndexes(), 0, NIL,)
   __clsAddMsg(SR_WORKAREA():classH, "GetControllingIndex", @SR_GetControllingIndex(), 0, NIL,)

   __clsAddMsg(SR_WORKAREA():classH, "aDbFields", __cls_IncData(SR_WORKAREA():classH), 32 + 1, NIL,)
   __clsAddMsg(SR_WORKAREA():classH, "GetFields", @SR_GetFields(), 0, NIL,)
   __clsAddMsg(SR_WORKAREA():classH, "GetFieldByName", @SR_GetFieldByName(), 0, NIL,)

   __clsAddMsg(SR_WORKAREA():classH, "cFilterExpression", __cls_IncData(SR_WORKAREA():classH), 32 + 1, NIL,)

   __clsModMsg(SR_WORKAREA():classH, "ParseForClause", @SR_NewParseForClause())

Return NIL

//----------------------------------------------------------------------------//

FUNCTION SR_GetIndexes(lOrdered)

   Local self := HB_QSelf()
   Local i

   lOrdered := lOrdered == NIL .OR. lOrdered
   IF ::aIndexes == NIL
      ::aIndexes := {}
      For i := 1 To Len(::aIndex)
         IF hb_regexLike("^\w+$", ::aIndex[i, 10])
            AAdd(::aIndexes, SR_DbIndex():new(self, ::aIndex[i, 10]))
         ENDIF
      Next i
   ENDIF
   IF lOrdered // order can change with set order to => we could also redefine DbSetOrder() to sort aIndexes each time the order change.
      ASort(::aIndexes, {|x, y|&(::cAlias)->(OrdNumber(x:cName)) < &(::cAlias)->(OrdNumber(y:cName))})
   ENDIF

Return ::aIndexes

//----------------------------------------------------------------------------//

FUNCTION SR_GetControllingIndex()

   Local self := HB_QSelf()
   Local aIndexes := ::GetIndexes(.F.)
   Local nIndex := &(::cAlias)->(OrdNumber())

   IF nIndex == 0
      Return NIL
   ENDIF

Return aIndexes[nIndex]

//----------------------------------------------------------------------------//

FUNCTION SR_GetFields()

   Local self := HB_QSelf()
   Local i
   Local save_slct
   Local nCount
   Local _aTypes
   Local _aNames
   Local _aLengths

   IF ::aDbFields == NIL
      save_slct := Select()
      Select(::cAlias)
      nCount := FCount()
      _aTypes := Array(nCount)
      _aNames := Array(nCount)
      _aLengths := Array(nCount)
      ::aDbFields := Array(nCount)
      AFields(_aNames, _aTypes, _aLengths)
      For i := 1 To nCount
         ::aDbFields[i] := SR_DbField():new(_aNames[i], _aTypes[i], _aLengths[i])
      Next i
      Select(save_slct)
   ENDIF

Return ::aDbFields

//----------------------------------------------------------------------------//

FUNCTION SR_GetFieldByName(cName)

   Local self := HB_QSelf()

Return SR_xFirst(::GetFields(), {|x|Lower(x:cName) == Lower(cName)})

//----------------------------------------------------------------------------//

// should be implemented : GetTranslations() and lFixVariables
FUNCTION SR_NewParseForClause(cFor, lFixVariables)

   Local self := HB_QSelf()
   Local oParser
   Local otranslator
   Local oCondition

   ::cFilterExpression := cFor

   oParser := SR_ConditionParser():new(::cAlias)
   otranslator := SR_MSSQLExpressionTranslator():new(::cAlias, lFixVariables, .T.)

   oCondition := oParser:Parse(cFor)

Return otranslator:Translate(oCondition)

//----------------------------------------------------------------------------//
