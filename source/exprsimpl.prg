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
// CLASS SR_ExpressionSimplifierBase
//----------------------------------------------------------------------------//

CLASS SR_ExpressionSimplifierBase

   EXPORTED:
   DATA cContext

   EXPORTED:
   DATA lFixVariables INIT .F.

   EXPORTED:
   DATA lIgnoreRelations INIT .F.

   EXPORTED:
   METHOD Simplify(oExpression) VIRTUAL

   EXPORTED:
   METHOD Assessable(oExpression) VIRTUAL

   PROTECTED:
   METHOD NewSimpleExpression(cContext, cClipperString) VIRTUAL

   PROTECTED:
   METHOD NewComposedExpression(cAlias, cExpression, oOperand1, oConnector, oOperand2) VIRTUAL

   PROTECTED:
   METHOD SimplifyComposition(oExpression)

   PROTECTED:
   METHOD CompositionAssessable(oExpression)

   EXPORTED:
   METHOD new(pFixVariables, pIgnoreRelations, pContext)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_ExpressionSimplifierBase:new(pFixVariables, pIgnoreRelations, pContext)

   IF pFixVariables != NIL
      ::lFixVariables := pFixVariables
   ENDIF
   IF pIgnoreRelations != NIL
      ::lIgnoreRelations := pIgnoreRelations
   ENDIF
   ::cContext := Upper(pContext)

Return SELF

//----------------------------------------------------------------------------//

METHOD SR_ExpressionSimplifierBase:SimplifyComposition(oExpression)

   Local oAlgebraSet
   Local newClipperString
   Local newOperands := {oExpression:oOperand1, oExpression:oOperand2}
   Local oSimpleExpression
   Local i

   For i := 1 To 2
      newOperands[i] := ::Simplify(newOperands[i])
      IF newOperands[i]:lIsSimple
         oSimpleExpression := newOperands[i]:oExpression
         oAlgebraSet := SR_AlgebraSet():new(oExpression:oOperator, oExpression:GetType())
         IF oAlgebraSet:cIdentityElement == Upper(newOperands[i]:Value)
            Return IIf(i == 1, ::Simplify(newOperands[2]), newOperands[1])
         ELSEIF oAlgebraSet:cAbsorbentElement != NIL .AND. oAlgebraSet:cAbsorbentElement == Upper(newOperands[i]:Value)
            Return ::NewSimpleExpression(oExpression:cContext, oAlgebraSet:cAbsorbentElement)
         ENDIF
      ENDIF
   Next i

   IF !newOperands[1] == oExpression:oOperand1 .OR. !newOperands[2] == oExpression:oOperand2
      newClipperString := newOperands[1]:oClipperExpression:cValue + " " + oExpression:oOperator:aSymbols[1] + " " + newOperands[2]:oClipperExpression:cValue
      Return ::NewComposedExpression(oExpression:cContext, newClipperString, newOperands[1], oExpression:oOperator, newOperands[2])
   ENDIF

   HB_SYMBOL_UNUSED(oSimpleExpression)

Return oExpression

//----------------------------------------------------------------------------//

METHOD SR_ExpressionSimplifierBase:CompositionAssessable(oExpression)
Return       (oExpression:oOperand1:lSimplified .OR. ::Assessable(oExpression:oOperand1)) ;
       .AND. (oExpression:oOperand2:lSimplified .OR. ::Assessable(oExpression:oOperand2))


//----------------------------------------------------------------------------//
// CLASS SR_ExpressionSimplifier FROM SR_ExpressionSimplifierBase
//----------------------------------------------------------------------------//

CLASS SR_ExpressionSimplifier FROM SR_ExpressionSimplifierBase

   HIDDEN:
   DATA _oConditionSimplifier

   HIDDEN:
   ACCESS oConditionSimplifier INLINE IIf(::_oConditionSimplifier == NIL, (::_oConditionSimplifier := SR_ConditionSimplifier():new(::lFixVariables, ::lIgnoreRelations, ::cContext)), ::_oConditionSimplifier)

   EXPORTED:
   METHOD Simplify(oExpression)

   EXPORTED:
   METHOD Assessable(oExpression)

   HIDDEN:
   METHOD ValueAssessable(oExpression)

   HIDDEN:
   METHOD FunctionAssessable(oExpression)

   PROTECTED:
   METHOD NewSimpleExpression(cContext, cClipperString) INLINE SR_ValueExpression():new(cContext, cClipperString)

   PROTECTED:
   METHOD NewComposedExpression(cAlias, cExpression, oOperand1, oConnector, oOperand2) INLINE SR_ComposedExpression():new(cAlias, cExpression, oOperand1, oConnector, oOperand2)

   EXPORTED:
   METHOD new(pFixVariables, pIgnoreRelations, pContext, pConditionSimplifier)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_ExpressionSimplifier:new(pFixVariables, pIgnoreRelations, pContext, pConditionSimplifier)

   ::_oConditionSimplifier := pConditionSimplifier

Return ::super:new(pFixVariables, pIgnoreRelations, pContext)

//----------------------------------------------------------------------------//

METHOD SR_ExpressionSimplifier:Simplify(oExpression)

   Local newValue
   Local i
   Local newParams
   Local lAtLeastOneParamSimplified
   Local oParameter
   Local oSimplifiedExpression
   Local result
   Local simplifier
   Local newClipperString
   Local lEvaluated := .F.

   IF oExpression:lSimplified
      Return oExpression
   ELSEIF ::Assessable(oExpression)
#ifdef __XHARBOUR__
      TRY
         newValue := oExpression:oClipperExpression:Evaluate()
         lEvaluated := .T.
      CATCH
      END
#else
      BEGIN SEQUENCE WITH __BreakBlock()
         newValue := oExpression:oClipperExpression:Evaluate()
         lEvaluated := .T.
      RECOVER
      END SEQUENCE
#endif
      IF lEvaluated
         Switch ValType(newValue)
         Case "C"
            newValue := "'" + newValue + "'"
            result := SR_ValueExpression():new(oExpression:cContext, newValue)
            Exit
         Case "N"
         Case "L"
         Case "U"
            newValue := cstr(newValue)
            result := SR_ValueExpression():new(oExpression:cContext, newValue)
            Exit
         Case "D"
            newValue := "'" + DToC(newValue) + "'"
            result := SR_FunctionExpression():new(oExpression:cContext, "ctod(" + newValue + ")", "ctod", {SR_Parameter():new(SR_ValueExpression():new(oExpression:cContext, newValue), .F.)})
         EndSwitch
      ENDIF
   ENDIF
   IF !lEvaluated
      IF oExpression:isKindOf("SR_ComposedExpression")
         result := ::SimplifyComposition(oExpression)
      ELSEIF oExpression:isKindOf("SR_FunctionExpression")
         newParams := {}
         lAtLeastOneParamSimplified := .F.
         For i := 1 To Len(oExpression:aParameters)
            oParameter := oExpression:aParameters[i]
            IF oParameter:oExpression:isKindOf("SR_ConditionBase")
               simplifier := ::oConditionSimplifier
            ELSE
               simplifier := SELF
            ENDIF
            IF oParameter:lIsByRef .OR. (oSimplifiedExpression := simplifier:Simplify(oParameter:oExpression)) == oParameter:oExpression
               AAdd(newParams, oParameter)
            ELSE
               AAdd(newParams, SR_Parameter():new(oSimplifiedExpression, .F.))
               lAtLeastOneParamSimplified := .T.
            ENDIF
         Next i
         IF lAtLeastOneParamSimplified
            newClipperString := oExpression:cFunctionName + "("
            For i := 1 To Len(newParams)
               newClipperString += newParams[i]:oExpression:oClipperExpression:cValue + IIf(i == Len(newParams), ")", ",")
            Next i
            result := SR_FunctionExpression():new(oExpression:cContext, newClipperString, oExpression:cFunctionName, newParams)
         ENDIF
      ENDIF
   ENDIF
   IF result == NIL
      result := oExpression
   ENDIF
   result:lSimplified := .T.

Return result

//----------------------------------------------------------------------------//

METHOD SR_ExpressionSimplifier:Assessable(oExpression)

   Local result

   IF oExpression:lAssessable != NIL
      Return oExpression:lAssessable
   ENDIF

   Do Case
   Case oExpression:isKindOf("SR_ValueExpression")
      result := ::ValueAssessable(oExpression)
   Case oExpression:isKindOf("SR_FunctionExpression")
      result := ::FunctionAssessable(oExpression)
   Case oExpression:isKindOf("SR_ComposedExpression")
      result := ::CompositionAssessable(oExpression)
   EndCase
   oExpression:lAssessable := result

Return result

//----------------------------------------------------------------------------//

METHOD SR_ExpressionSimplifier:ValueAssessable(oExpression)

   Local lRet

#ifdef __XHARBOUR__
   Do Case
   Case oExpression:ValueType == "value"
      lRet := .T.
   Case oExpression:ValueType == "variable"
      lRet := ::lFixVariables
   Case oExpression:ValueType == "field"
      lRet := (::lIgnoreRelations .OR. !::cContext == oExpression:cContext .AND. Len(SR_RelationManager():new():GetRelations(::cContext, oExpression:cContext)) == 0) .AND. ::lFixVariables
   EndCase
#else
   Switch oExpression:ValueType
   Case "value"
      lRet := .T.
      Exit
   Case "variable"
      lRet := ::lFixVariables
      Exit
   Case "field"
      lRet := (::lIgnoreRelations .OR. !::cContext == oExpression:cContext .AND. Len(SR_RelationManager():new():GetRelations(::cContext, oExpression:cContext)) == 0) .AND. ::lFixVariables
   EndSwitch
#endif

Return lRet

//----------------------------------------------------------------------------//

METHOD SR_ExpressionSimplifier:FunctionAssessable(oExpression)

   Local item
   Local simplifier

   For Each item In oExpression:aParameters
      IF item:oExpression:isKindOf("SR_ConditionBase")
         simplifier := ::oConditionSimplifier
      ELSE
         simplifier := SELF
      ENDIF
      IF !simplifier:Assessable(item:oExpression)
         Return .F.
      ENDIF
   Next

Return __DynsIsFun(__DynsGetIndex(oExpression:cFunctionName)) ;
   .AND. !oExpression:cFunctionName == "deleted" ;
   .AND. !oExpression:cFunctionName == "recno"

//----------------------------------------------------------------------------//
// CLASS SR_ConditionSimplifier FROM SR_ExpressionSimplifierBase
//----------------------------------------------------------------------------//

CLASS SR_ConditionSimplifier FROM SR_ExpressionSimplifierBase

   HIDDEN:
   DATA _oExpressionSimplifier

   EXPORTED:
   METHOD Simplify(oCondition)

   EXPORTED:
   METHOD Assessable(oCondition)

   HIDDEN:
   METHOD BooleanExprAssessable(oCondition)

   HIDDEN:
   METHOD ComparisonAssessable(oCondition)

   PROTECTED:
   METHOD NewSimpleExpression(cContext, cClipperString) INLINE SR_BooleanExpression():new(cContext, cClipperString, SR_ValueExpression():new(cContext, cClipperString))

   PROTECTED:
   METHOD NewComposedExpression(cAlias, cExpression, oOperand1, oConnector, oOperand2) INLINE SR_ComposedCondition():new(cAlias, cExpression, oOperand1, oConnector, oOperand2)

   EXPORTED:
   METHOD new(pFixVariables, pIgnoreRelations, pContext)

ENDCLASS

//----------------------------------------------------------------------------//

METHOD SR_ConditionSimplifier:new(pFixVariables, pIgnoreRelations, pContext)

   ::_oExpressionSimplifier := SR_ExpressionSimplifier():new(pFixVariables, pIgnoreRelations, pContext, SELF)

Return ::super:new(pFixVariables, pIgnoreRelations, pContext)

//----------------------------------------------------------------------------//

METHOD SR_ConditionSimplifier:Simplify(oCondition)

   Local newValue
   Local newOperand1
   Local newOperand2
   Local newExpression
   Local result
   Local newClipperString

   IF oCondition:lSimplified
      Return oCondition
   ELSEIF oCondition:isKindOf("SR_BooleanExpression")
      newExpression := ::_oExpressionSimplifier:Simplify(oCondition:oExpression)
      IF !newExpression == oCondition:oExpression
         result := SR_ConvertToCondition(newExpression)
      ENDIF
   ELSEIF oCondition:isKindOf("SR_Comparison")
      newOperand1 := ::_oExpressionSimplifier:Simplify(oCondition:oOperand1)
      newOperand2 := ::_oExpressionSimplifier:Simplify(oCondition:oOperand2)
      newClipperString := newOperand1:oClipperExpression:cValue + " " + oCondition:oOperator:aSymbols[1] + " " + newOperand2:oClipperExpression:cValue
      IF newOperand1:isKindOf("SR_ValueExpression") .AND. newOperand1:ValueType == "value" .AND. newOperand2:isKindOf("SR_ValueExpression") .AND. newOperand2:ValueType == "value"
         newValue := cstr(&newClipperString)
         result := SR_BooleanExpression():new(oCondition:cContext, newValue, SR_ValueExpression():new(oCondition:cContext, newValue))
      ELSEIF !newOperand1 == oCondition:oOperand1 .OR. !newOperand2 == oCondition:oOperand2
         result := SR_Comparison():new(oCondition:cContext, newClipperString, newOperand1, oCondition:oOperator, newOperand2)
      ENDIF
   ELSEIF oCondition:isKindOf("SR_ComposedCondition")
      result := ::SimplifyComposition(oCondition)
   ENDIF
   IF result == NIL
      result := oCondition
   ENDIF
   result:lDenied := oCondition:lDenied
   oCondition:lSimplified := .T.

Return result

//----------------------------------------------------------------------------//

METHOD SR_ConditionSimplifier:Assessable(oCondition)

   Local result

   IF oCondition:lAssessable != NIL
      Return oCondition:lAssessable
   ENDIF
   Do Case
   Case oCondition:isKindOf("SR_BooleanExpression")
      result := ::BooleanExprAssessable(oCondition)
   Case oCondition:isKindOf("SR_Comparison")
      result := ::ComparisonAssessable(oCondition)
   Case oCondition:isKindOf("SR_ComposedCondition")
      result := ::CompositionAssessable(oCondition)
   EndCase
   oCondition:lAssessable := result

Return result

//----------------------------------------------------------------------------//

METHOD SR_ConditionSimplifier:BooleanExprAssessable(oCondition)
Return ::_oExpressionSimplifier:Assessable(oCondition:oExpression)

//----------------------------------------------------------------------------//

METHOD SR_ConditionSimplifier:ComparisonAssessable(oCondition)
Return       ::_oExpressionSimplifier:Assessable(oCondition:oOperand1) ;
       .AND. ::_oExpressionSimplifier:Assessable(oCondition:oOperand2)

//----------------------------------------------------------------------------//
