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

//----------------------------------------------------------------------------//
// CLASS SR_Operator
//----------------------------------------------------------------------------//

CLASS SR_Operator

   HIDDEN:
   DATA _cPattern

   EXPORTED:
   DATA cName
   DATA aSymbols

   EXPORTED:
   ACCESS cPattern

   EXPORTED:
   METHOD new(pName, pSymbols)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_Operator:new(pName, pSymbols)

   ::cName := pName
   ::aSymbols := pSymbols

Return SELF

//----------------------------------------------------------------------------//

METHOD SR_Operator:cPattern()

   IF ::_cPattern == NIL
      ::_cPattern := SR_cJoin(::aSymbols, "|")
      ::_cPattern := SR_cPattern(::_cPattern)
   ENDIF

Return ::_cPattern

//----------------------------------------------------------------------------//
// CLASS SR_ComparisonOperator FROM SR_Operator
//----------------------------------------------------------------------------//

CLASS SR_ComparisonOperator FROM SR_Operator

   EXPORTED:
   METHOD new(pName, pSymbols)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_ComparisonOperator:new(pName, pSymbols)

   ::super:new(pName, pSymbols)

Return SELF

//----------------------------------------------------------------------------//
// CLASS SR_SerialOperator FROM SR_Operator
//----------------------------------------------------------------------------//

CLASS SR_SerialOperator FROM SR_Operator

   PROTECTED:
   DATA _nPriority

   EXPORTED:
   ACCESS nPriority INLINE ::_nPriority

   EXPORTED:
   METHOD new(pName, pSymbols)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_SerialOperator:new(pName, pSymbols)

   ::super:new(pName, pSymbols)

Return SELF

//----------------------------------------------------------------------------//
// CLASS SR_LogicalOperator FROM SR_SerialOperator
//----------------------------------------------------------------------------//

CLASS SR_LogicalOperator FROM SR_SerialOperator

   EXPORTED:
   METHOD new(pName, pSymbols)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_LogicalOperator:new(pName, pSymbols)

   ::super:new(pName, pSymbols)
   IF pName == "and"
      ::_nPriority := 1
   ELSEIF pName == "or"
      ::_nPriority := 0
   ENDIF

Return SELF

//----------------------------------------------------------------------------//
// CLASS SR_ArithmeticOperator FROM SR_SerialOperator
//----------------------------------------------------------------------------//

CLASS SR_ArithmeticOperator FROM SR_SerialOperator

   EXPORTED:
   METHOD new(pName, pSymbols)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_ArithmeticOperator:new(pName, pSymbols)

   ::super:new(pName, pSymbols)
#ifdef __XHARBOUR__
   Do Case
   Case pName == "exponent"
      ::_nPriority := 2
   Case pName == "multiplied" .OR. pName == "divided"
      ::_nPriority := 1
   Case pName == "plus" .OR. pName == "minus"
      ::_nPriority := 0
   EndCase
#else
   Switch pName
   Case "exponent"
      ::_nPriority := 2
      Exit
   Case "multiplied"
   Case "divided"
      ::_nPriority := 1
      Exit
   Case "plus"
   Case "minus"
      ::_nPriority := 0
   EndSwitch
#endif

Return SELF

//----------------------------------------------------------------------------//
// CLASS SR_AlgebraSet
//----------------------------------------------------------------------------//

CLASS SR_AlgebraSet

   EXPORTED:
   DATA oOperator READONLY

   EXPORTED:
   DATA cType READONLY

   EXPORTED:
   DATA cIdentityElement READONLY

   EXPORTED:
   DATA cAbsorbentElement READONLY

   EXPORTED:
   METHOD new(pOperator, pType)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_AlgebraSet:new(pOperator, pType)

   ::oOperator := pOperator
   ::cType := pType

#ifdef __XHARBOUR__
   Do Case
   Case ::oOperator:cName == "plus" .OR. ::oOperator:cName == "minus"
      Switch ::cType
      Case "C"
         ::cIdentityElement := "''"
         Exit
      Case "N"
         ::cIdentityElement := "0"
         Exit
      Case "D"
         ::cIdentityElement := "0"
      EndSwitch
   Case ::oOperator:cName == "multiplied" .OR. ::oOperator:cName == "divided" .OR. ::oOperator:cName == "exponent"
      ::cIdentityElement := "1"
      ::cAbsorbentElement := "0"
      ::cType := "N"
   Case ::oOperator:cName == "and"
      ::cIdentityElement := ".T."
      ::cAbsorbentElement := ".F."
      ::cType := "L"
   Case ::oOperator:cName == "or"
      ::cIdentityElement := ".F."
      ::cAbsorbentElement := ".T."
      ::cType := "L"
   EndCase
#else
   Switch ::oOperator:cName
   Case "plus"
   Case "minus"
      Switch ::cType
      Case "C"
         ::cIdentityElement := "''"
         Exit
      Case "N"
         ::cIdentityElement := "0"
         Exit
      Case "D"
         ::cIdentityElement := "0"
      EndSwitch
      Exit
   Case "multiplied"
   Case "divided"
   Case "exponent"
      ::cIdentityElement := "1"
      ::cAbsorbentElement := "0"
      ::cType := "N"
      Exit
   Case "and"
      ::cIdentityElement := ".T."
      ::cAbsorbentElement := ".F."
      ::cType := "L"
      Exit
   Case "or"
      ::cIdentityElement := ".F."
      ::cAbsorbentElement := ".T."
      ::cType := "L"
   EndSwitch
#endif

Return SELF

//----------------------------------------------------------------------------//
// CLASS SR_ISerialComposition
//----------------------------------------------------------------------------//

CLASS SR_ISerialComposition // just a dummy class that is used as interface
ENDCLASS

//----------------------------------------------------------------------------//
// CLASS SR_ExpressionBase
//----------------------------------------------------------------------------//

CLASS SR_ExpressionBase

   HIDDEN:
   DATA _oWorkArea

   EXPORTED:
   DATA lSimplified INIT .F.

   EXPORTED:
   DATA lAssessable

   EXPORTED:
   DATA lIsSimple INIT .F.

   EXPORTED:
   DATA oClipperExpression

   EXPORTED:
   DATA cContext

   EXPORTED:
   METHOD GetType() VIRTUAL

   EXPORTED:
   ACCESS oWorkArea

   EXPORTED:
   METHOD new(pContext, pClipperString)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_ExpressionBase:new(pContext, pClipperString)

   ::oClipperExpression := SR_ClipperExpression():new(pContext, pClipperString)
   ::cContext := Upper(pContext)

Return SELF

//----------------------------------------------------------------------------//

METHOD SR_ExpressionBase:oWorkArea()

   IF ::_oWorkArea == NIL
      ::_oWorkArea := SR_oGetWorkarea(::cContext)
   ENDIF

Return ::_oWorkArea

//----------------------------------------------------------------------------//
// CLASS SR_ConditionBase FROM SR_ExpressionBase
//----------------------------------------------------------------------------//

CLASS SR_ConditionBase FROM SR_ExpressionBase

   PROTECTED:
   DATA lDenied_ INIT .F. // bug with _lDenied, so I use lDenied_

   EXPORTED:
   ACCESS lDenied
   ASSIGN lDenied(value) INLINE ::lDenied(value)

   EXPORTED:
   METHOD GetType() INLINE "L"

   EXPORTED:
   METHOD new(pContext, pClipperString) INLINE ::super:new(pContext, pClipperString)

   EXPORTED:
   METHOD new2(pContext, pClipperString, pDenied)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_ConditionBase:new2(pContext, pClipperString, pDenied)

   ::lDenied_ := pDenied

Return ::super:new(pContext, pClipperString)

//----------------------------------------------------------------------------//

METHOD SR_ConditionBase:lDenied(value)

   IF value != NIL .AND. value != ::lDenied_
      ::lDenied_ := value
      ::oClipperExpression := SR_ClipperExpression():new(::cContext, "!(" + ::oClipperExpression:cValue + ")")
   ENDIF

Return ::lDenied_

//----------------------------------------------------------------------------//
// CLASS SR_BooleanExpression FROM SR_ConditionBase
//----------------------------------------------------------------------------//

CLASS SR_BooleanExpression FROM SR_ConditionBase

   EXPORTED:
   DATA oExpression

   EXPORTED:
   ACCESS Value INLINE IIf(::lDenied_, IIf(Upper(::oExpression:Value) == ".T.", ".F.", ".T."), ::oExpression:Value)

   EXPORTED:
   ACCESS lDenied
   ASSIGN lDenied(value) INLINE ::lDenied(value)

   EXPORTED:
   METHOD new(pContext, pClipperString, pExpr)

   EXPORTED:
   METHOD new2(pContext, pClipperString, pDenied, pExpr)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_BooleanExpression:new2(pContext, pClipperString, pDenied, pExpr)

   ::lDenied_ := pDenied

Return ::new(pContext, pClipperString, pExpr)

//----------------------------------------------------------------------------//

METHOD SR_BooleanExpression:new(pContext, pClipperString, pExpr)

   ::super:new(pContext, pClipperString)
   ::oExpression := pExpr
   ::lIsSimple := pExpr:lIsSimple
   ::lSimplified := pExpr:lSimplified

Return SELF

//----------------------------------------------------------------------------//

// not very usefull, but cleaner
METHOD SR_BooleanExpression:lDenied(value)

   IF value != NIL .AND. value != ::lDenied_ .AND. ::lIsSimple .AND. ::oExpression:ValueType = "value"
      ::lDenied_ := value
      ::oClipperExpression := SR_ClipperExpression():new(::cContext, ::Value)
      Return ::lDenied_
   ENDIF

Return ::super:lDenied(value)

//----------------------------------------------------------------------------//
// CLASS SR_ComposedConditionBase FROM SR_ConditionBase
//----------------------------------------------------------------------------//

CLASS SR_ComposedConditionBase FROM SR_ConditionBase

   EXPORTED:
   DATA oOperand1
   DATA oOperand2
   DATA oOperator

   EXPORTED:
   METHOD new(pContext, pClipperString, pOperand1, pOperator, pOperand2)

   EXPORTED:
   METHOD new2(pContext, pClipperString, pDenied, pOperand1, pOperator, pOperand2)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_ComposedConditionBase:new2(pContext, pClipperString, pDenied, pOperand1, pOperator, pOperand2)

   ::lDenied_ := pDenied

Return ::new(pContext, pClipperString, /*pExpr,*/ pOperand1, pOperator, pOperand2)

//----------------------------------------------------------------------------//

METHOD SR_ComposedConditionBase:new(pContext, pClipperString, pOperand1, pOperator, pOperand2)

   ::super:new(pContext, pClipperString)
   ::oOperand1 := pOperand1
   ::oOperand2 := pOperand2
   ::oOperator := pOperator

Return SELF

//----------------------------------------------------------------------------//
// CLASS SR_Comparison FROM SR_ComposedConditionBase
//----------------------------------------------------------------------------//

CLASS SR_Comparison FROM SR_ComposedConditionBase
ENDCLASS

//----------------------------------------------------------------------------//
// CLASS SR_ComposedCondition FROM SR_ComposedConditionBase
//----------------------------------------------------------------------------//

CLASS SR_ComposedCondition FROM SR_ComposedConditionBase
ENDCLASS

//----------------------------------------------------------------------------//
// CLASS SR_Expression FROM SR_ExpressionBase
//----------------------------------------------------------------------------//

CLASS SR_Expression FROM SR_ExpressionBase

   EXPORTED:
   METHOD GetType()

   EXPORTED:
   METHOD new(pContext, pClipperString) inline ::super:new(pContext, pClipperString)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_Expression:GetType()
Return ::oClipperExpression:cType

//----------------------------------------------------------------------------//
// CLASS SR_ValueExpression FROM SR_Expression
//----------------------------------------------------------------------------//

CLASS SR_ValueExpression FROM SR_Expression

   EXPORTED:
   DATA Value

   EXPORTED:
   DATA ValueType

   HIDDEN:
   DATA cType

   EXPORTED:
   METHOD GetType()

   EXPORTED:
   ACCESS oExpression INLINE self // usefull to implement the same interface than ValueExpression

   EXPORTED:
   METHOD new(pContext, pValue)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_ValueExpression:new(pContext, pValue)

   ::super:new(pContext, AllTrim(pValue))

   IF AScan(::oWorkArea:aNames, {|x|x == Upper(pValue)}) > 0
      ::ValueType := "field"
   ELSEIF hb_regexLike("\w+", pValue) .AND. hb_regexLike("\d+", !pValue) .AND. !Lower(pValue) == "nil"
      ::ValueType := "variable"
   ELSE
      ::ValueType := "value"
      ::lSimplified := .T.
   ENDIF

   ::Value := ::oClipperExpression:cValue
   ::lIsSimple := .T.

Return SELF

//----------------------------------------------------------------------------//

// method redefined because it's faster than evaluate the expression.
METHOD SR_ValueExpression:GetType()

   IF ::cType == NIL
#ifdef __XHARBOUR__
      Do Case
      Case ::ValueType == "field"
         ::cType := ::oWorkArea:GetFieldByName(::Value):cType
      Case ::ValueType == "variable"
         ::cType := ::super:GetType()
      Case ::ValueType == "value"
         IF hb_regexLike("\d+", ::Value)
            ::cType := "N"
         ELSEIF hb_regexLike("'.*'", ::Value)
            ::cType := "C"
         ELSEIF AScan({".T.", ".F."}, Upper(::Value)) > 0
            ::cType := "L"
         ENDIF
      Otherwise
         ::cType := "U"
      EndCase
#else
      Switch ::ValueType
      Case "field"
         ::cType := ::oWorkArea:GetFieldByName(::Value):cType
         Exit
      Case "variable"
         ::cType := ::super:GetType()
         Exit
      Case "value"
         IF hb_regexLike("\d+", ::Value)
            ::cType := "N"
         ELSEIF hb_regexLike("'.*'", ::Value)
            ::cType := "C"
         ELSEIF AScan({".T.", ".F."}, Upper(::Value)) > 0
            ::cType := "L"
         ENDIF
         Exit
      Otherwise
         ::cType := "U"
      EndSwitch
#endif
   ENDIF

Return ::cType

//----------------------------------------------------------------------------//
// CLASS SR_FunctionExpression FROM SR_Expression
//----------------------------------------------------------------------------//

CLASS SR_FunctionExpression FROM SR_Expression

   EXPORTED:
   DATA cFunctionName
   DATA aParameters

   EXPORTED:
   METHOD new(pContext, pClipperString, pFunctionName, aParameters)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_FunctionExpression:new(pContext, pClipperString, pFunctionName, aParameters)

   ::super:new(pContext, pClipperString)
   ::cFunctionName := Lower(pFunctionName)
   ::aParameters := aParameters

Return SELF

//----------------------------------------------------------------------------//
// CLASS SR_Parameter
//----------------------------------------------------------------------------//

CLASS SR_Parameter

   EXPORTED:
   DATA lIsByRef
   DATA oExpression

   EXPORTED:
   METHOD new(pExpression, pIsByRef)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_Parameter:new(pExpression, pIsByRef)

   ::oExpression := pExpression
   ::lIsByRef := pIsByRef

Return SELF

//----------------------------------------------------------------------------//
// CLASS SR_ComposedExpression FROM SR_Expression
//----------------------------------------------------------------------------//

CLASS SR_ComposedExpression FROM SR_Expression

   EXPORTED:
   DATA oOperand1
   DATA oOperand2
   DATA oOperator

   HIDDEN:
   DATA cType

   EXPORTED:
   METHOD GetType()

   EXPORTED:
   METHOD new(pContext, pClipperString, pOperand1, pOperator, pOperand2)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_ComposedExpression:new(pContext, pClipperString, pOperand1, pOperator, pOperand2)

   ::super:new(pContext, pClipperString)
   ::oOperand1 := pOperand1
   ::oOperand2 := pOperand2
   ::oOperator := pOperator

Return SELF

//----------------------------------------------------------------------------//

METHOD SR_ComposedExpression:GetType()

   Local cOperand1Type

   IF ::cType == NIL
      cOperand1Type := ::oOperand1:GetType()
      IF AScan({"plus", "minus"}, ::oOperator:cName) > 0 .AND. cOperand1Type == "N" // date + numeric
         ::cType := ::oOperand2:GetType()
      ELSE
         ::cType := cOperand1Type
      ENDIF
   ENDIF

Return ::cType

//----------------------------------------------------------------------------//
// FUNCTIONS
//----------------------------------------------------------------------------//

Procedure SR_Visualize(oExpression) // for debuging

   Local item

   alert(oExpression:className() + " - workarea: " + oExpression:cContext)
   IF oExpression:isKindOf("SR_ConditionBase")
      IF oExpression:lDenied
         alert("not")
      ENDIF
   ENDIF
   IF oExpression:isKindOf("SR_BooleanExpression")
      SR_Visualize(oExpression:oExpression)
   ELSEIF oExpression:isKindOf("SR_Comparison") .OR. oExpression:isKindOf("SR_ComposedCondition") .OR. oExpression:isKindOf("SR_ComposedExpression")
      SR_Visualize(oExpression:oOperand1)
      alert(oExpression:oOperator:cName)
      SR_Visualize(oExpression:oOperand2)
   ELSEIF oExpression:isKindOf("SR_ValueExpression")
      alert(oExpression:Value)
   ELSEIF oExpression:isKindOf("SR_FunctionExpression")
      alert(oExpression:cFunctionName)
      alert(cstr(Len(oExpression:aParameters)) + " parameter(s) :")
      For Each item In oExpression:aParameters
         SR_Visualize(item:oExpression)
      Next
   ENDIF

Return

//----------------------------------------------------------------------------//

FUNCTION SR_CollectAliases(oExpression, aAliases)

   Local item

   SR_aAddDistinct(aAliases, oExpression:cContext, {|x|Lower(x)})
   IF oExpression:isKindOf("SR_BooleanExpression")
      SR_CollectAliases(oExpression:oExpression, aAliases)
   ELSEIF oExpression:isKindOf("SR_Comparison") .OR. oExpression:isKindOf("SR_ComposedCondition") .OR. oExpression:isKindOf("SR_ComposedExpression")
      SR_CollectAliases(oExpression:oOperand1, aAliases)
      SR_CollectAliases(oExpression:oOperand2, aAliases)
   ELSEIF oExpression:isKindOf("SR_FunctionExpression")
      For Each item In oExpression:aParameters
         SR_CollectAliases(item:oExpression, aAliases)
      Next
   ENDIF

Return aAliases

//----------------------------------------------------------------------------//

FUNCTION SR_ConvertToCondition(oExpression)

   IF !oExpression:isKindOf("SR_ComposedExpression") .AND. oExpression:GetType() == "L"
      Return SR_BooleanExpression():new(oExpression:cContext, oExpression:oClipperExpression:cValue, oExpression)
   ENDIF

Return NIL

//----------------------------------------------------------------------------//
