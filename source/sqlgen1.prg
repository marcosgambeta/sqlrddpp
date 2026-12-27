// SQL Code Generator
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

#include <error.ch>

#include "sqlrdd.ch"
#include "sqlrddpp.ch"
#include "msg.ch"
#include "hbsql.ch"
#include "sqlrddsetup.ch"

// Readble Macros

#define cJoinWords(nType, nSystemID)    s_aJoinWords[nSystemID,nType]

#define SKIPFWD            nIP++;uData:=apCode[nIP]
#define PARAM_SOLV         IIf(HB_IsBlock(aParam[uData+1]),Eval(aParam[uData+1]),aParam[uData+1])
#define RECURSIVE_CALL     nIP++;cSql+=SR_SQLCodeGen2(apCode,aParam,nSystemId,lIdent,@nIP,nContext,@nSpaces,lParseTableName);Exit
#define GETPARAM           cSql+=IIf(uData+1<=Len(aParam),PARAM_SOLV,"##PARAM_"+StrZero(uData+1,3)+"_NOT_SUPPLIED##");nIP++;Exit
#define GETPARAM_QUOTED    cSql+=IIf(uData+1<=Len(aParam),SR_DBQUALIFY(PARAM_SOLV, nSystemID),"##PARAM_"+StrZero(uData+1,3)+"_NOT_SUPPLIED##");nIP++;Exit
#define GETPARAM_VALUE     cSql+=IIf(uData+1<=Len(aParam),SR_SQLQuotedString(PARAM_SOLV,nSystemID),"##PARAM_"+StrZero(uData+1,3)+"_NOT_SUPPLIED##");nIP++;Exit
#define GETPARAM_VAL_2     uData:=IIf(uData+1<=Len(aParam),SR_DBQUALIFY(PARAM_SOLV,nSystemID),"##PARAM_"+StrZero(uData+1,3)+"_NOT_SUPPLIED##")
#define GETPARAM_VALNN     cSql+=IIf(uData+1<=Len(aParam),SR_SQLQuotedString(PARAM_SOLV,nSystemID,.T.),"##PARAM_"+StrZero(uData+1,3)+"_NOT_NULL_NOT_SUPPLIED##");nIP++;Exit
#define FIX_PRE_WHERE      IIf(nContext==SQL_CONTEXT_SELECT_PRE_WHERE,(nContext:=SQL_CONTEXT_SELECT_WHERE,cSql+=" WHERE "),IIf(nContext==SQL_CONTEXT_SELECT_PRE_WHERE2,(nContext:=SQL_CONTEXT_SELECT_WHERE,cSql+=" AND "),))
#define PASSTHROUGH        nIP++;EXIT
#define IDENTSPACE         space(nSpaces)
//#define TABLE_OPTIMIZER    IIf(nSystemId==SQLRDD_RDBMS_MSSQL7,IIf(lLocking," WITH (UPDLOCK)", " WITH (NOLOCK)"),"")
#define TABLE_OPTIMIZER    IIf(nSystemId==SQLRDD_RDBMS_MSSQL7,IIf(lLocking," WITH (UPDLOCK)", ""),"")
#define COMMAND_OPTIMIZER  IIf(nSystemId==SQLRDD_RDBMS_SYBASE,IIf(lLocking,"", " AT ISOLATION READ UNCOMMITTED "),"")
#define SELECT_OPTIMIZER1  ""
#define SELECT_OPTIMIZER2  IIf(nSystemId==SQLRDD_RDBMS_ORACLE,IIf(lLocking," FOR UPDATE", ""),"")
#define NEWLINE            IIf(lIdent,SR_CRLF,"")

#xtranslate Default(<Var>, <xVal>) => IIf(<Var> == NIL, <Var> := <xVal>, NIL)

Static s_bTableInfo
Static s_bIndexInfo

Static s_nRecordNum := 0
Static s_bNextRecord
Static s_aJoinWords

// SQL Code generation

FUNCTION SR_SQLCodeGen(apCode, aParam, nSystemId, lIdent, lParseTableName)
Return SR_SQLCodeGen2(apCode, aParam, nSystemId, lIdent, , , , lParseTableName)

Static Function SR_SQLCodeGen2(apCode, aParam, nSystemId, lIdent, nIP, nContext, nSpaces, lParseTableName)

   Local cSql
   Local nCommand
   Local uData
   Local nDepht
   Local nErrorId
   Local aRet
   Local nFlt
   Local cTmp
   Local cAtual
   Local cAtual2
   Local nPos
   Local cTbl
   Local outer
   Local aFilters := {}
   Local lLocking := .F.
   Local nLen := Len(apCode)
   Local bError := Errorblock()
   Local aLJoins := {}             // A, B, Expression
   Local aTables := {}             // TableName
   Local aQualifiedTables := {}             // Owner.TableName
   Local aAlias := {}
   Local aOuters := {}
   Local cSqlCols := ""
   Local cTrailler := ""

   Default(nSystemId, SR_GetConnection():nSystemID)
   Default(nIP, 1)
   Default(aParam, {})
   //Default(nContext, SQL_CONTEXT_RESET)
   Default(lIdent, .T.)
   Default(lParseTableName, .T.)

   nContext := SQL_CONTEXT_RESET

   IF nSpaces == NIL
      nSpaces := 0
   ELSEIF lIdent
      nSpaces += 2
   ENDIF

   cSql := ""
   nDepht := 0

   BEGIN SEQUENCE

      Do While .T.

         IF nIp > nLen .OR. nDepht < 0    // nDepht controls recursivity
            Exit
         ENDIF

         nCommand := apCode[nIP]

         Switch nCommand
         Case SQL_PCODE_SELECT
            cSql += "SELECT" + SELECT_OPTIMIZER1 + NEWLINE + IDENTSPACE + "  "
            nContext := SQL_CONTEXT_SELECT_LIST
            PASSTHROUGH
         Case SQL_PCODE_UPDATE
            cSql += "UPDATE " + NEWLINE + IDENTSPACE + "  "
            nContext := SQL_CONTEXT_UPDATE
            PASSTHROUGH
         Case SQL_PCODE_LOCK
            lLocking := .T.
            PASSTHROUGH
         Case SQL_PCODE_NOLOCK
            lLocking := .F.
            PASSTHROUGH
         Case SQL_PCODE_INSERT
            cSql += "INSERT INTO "
            nContext := SQL_CONTEXT_INSERT
            PASSTHROUGH
         Case SQL_PCODE_INSERT_VALUES
            cSql += NEWLINE + " VALUES" + NEWLINE + IDENTSPACE + "  "
            PASSTHROUGH
         Case SQL_PCODE_DELETE
            cSql += "DELETE FROM "
            nContext := SQL_CONTEXT_DELETE
            PASSTHROUGH
         Case SQL_PCODE_COLUMN_NAME
            SKIPFWD
            FIX_PRE_WHERE
            cSql += SR_DBQUALIFY(uData, nSystemID)
            PASSTHROUGH
         Case SQL_PCODE_COLUMN_BY_VALUE
            SKIPFWD
            FIX_PRE_WHERE
            cSql += SR_SQLQuotedString(uData, nSystemID, .T.)
            PASSTHROUGH
         Case SQL_PCODE_COLUMN_PARAM
            SKIPFWD
            FIX_PRE_WHERE
            GETPARAM_VALUE
         Case SQL_PCODE_COLUMN_PARAM_NOTNULL
            SKIPFWD
            FIX_PRE_WHERE
            GETPARAM_VALNN
         Case SQL_PCODE_COLUMN_NAME_PARAM
            SKIPFWD
            FIX_PRE_WHERE
            GETPARAM_QUOTED
         Case SQL_PCODE_COLUMN_BINDVAR
            SKIPFWD
            FIX_PRE_WHERE
            cSql += SR_SQLQuotedString(&uData, nSystemID, .T.)
            PASSTHROUGH
         Case SQL_PCODE_COLUMN_NAME_BINDVAR
            SKIPFWD
            FIX_PRE_WHERE
            cSql += SR_DBQUALIFY(&uData, nSystemID)
            PASSTHROUGH
         Case SQL_PCODE_COLUMN_ALIAS
            SKIPFWD
            FIX_PRE_WHERE
            cSql += SR_DBQUALIFY(uData, nSystemID) + "."
            PASSTHROUGH
         Case SQL_PCODE_COLUMN_NO_AS
            PASSTHROUGH
         Case SQL_PCODE_COLUMN_AS
            SKIPFWD
            cSql += " AS " + SR_DBQUALIFY(uData, nSystemID)
            PASSTHROUGH
         Case SQL_PCODE_NO_WHERE
            IF Len(aFilters) > 0
               cSql += NEWLINE + IDENTSPACE + "WHERE"
               For nFlt := 1 To Len(aFilters)
                  cSql += NEWLINE + IDENTSPACE + IIf(nFlt > 1, " AND ", "  ") + aFilters[nFlt]
               Next nFlt
               cSql += " "
            ENDIF
            nContext := SQL_CONTEXT_RESET
            PASSTHROUGH
         Case SQL_PCODE_WHERE
            IF Len(aFilters) > 0
               cSql += NEWLINE + IDENTSPACE + "WHERE "
               For nFlt := 1 To Len(aFilters)
                  cSql += NEWLINE + IDENTSPACE + IIf(nFlt > 1, " AND ", "  ") + aFilters[nFlt]
               Next nFlt
               nContext := SQL_CONTEXT_SELECT_PRE_WHERE2
            ELSE
               nContext := SQL_CONTEXT_SELECT_PRE_WHERE
            ENDIF
            PASSTHROUGH
         Case SQL_PCODE_TABLE_NAME
            SKIPFWD
            IF lParseTableName
               aRet := Eval(s_bTableInfo, uData, nSystemId)
               AAdd(aTables, aRet[SR_TABLE_INFO_TABLE_NAME])
               AAdd(aQualifiedTables, aRet[SR_TABLE_INFO_QUALIFIED_NAME])
               IF nContext == SQL_CONTEXT_UPDATE
                  cSql += aRet[SR_TABLE_INFO_QUALIFIED_NAME]
                  SR_SolveFilters(aFilters, aRet, , nSystemID)
                  cSql +=  NEWLINE + " SET" + NEWLINE + "  "
               ENDIF
               IF nContext == SQL_CONTEXT_DELETE
                  cSql += aRet[SR_TABLE_INFO_QUALIFIED_NAME]
                  SR_SolveFilters(aFilters, aRet, , nSystemID)
               ENDIF
               IF nContext == SQL_CONTEXT_INSERT
                  cSql += aRet[SR_TABLE_INFO_QUALIFIED_NAME]
                  cSql +=  NEWLINE + IDENTSPACE + "  "
               ENDIF
            ELSE
               AAdd(aTables, uData)
               AAdd(aQualifiedTables, uData)
               IF nContext == SQL_CONTEXT_UPDATE
                  cSql += uData
                  cSql +=  NEWLINE + " SET" + NEWLINE + "  "
               ENDIF
               IF nContext == SQL_CONTEXT_DELETE
                  cSql += uData
               ENDIF
               IF nContext == SQL_CONTEXT_INSERT
                  cSql += uData
                  cSql +=  NEWLINE + IDENTSPACE + "  "
               ENDIF
            ENDIF
            PASSTHROUGH
         Case SQL_PCODE_TABLE_NO_ALIAS
            AAdd(aAlias, "")
            PASSTHROUGH
         Case SQL_PCODE_TABLE_ALIAS
            SKIPFWD
            AAdd(aAlias, SR_DBQUALIFY(uData, nSystemID))
            PASSTHROUGH
         Case SQL_PCODE_TABLE_PARAM
            SKIPFWD
            IF lParseTableName
               aRet := Eval(s_bTableInfo, IIf(uData + 1 <= Len(aParam), IIf(HB_IsBlock(aParam[uData + 1]), Eval(aParam[uData + 1]), aParam[uData + 1]), "##PARAM_" + StrZero(uData + 1, 3) + "_NOT_SUPPLIED##"), nSystemId)
               IF nContext != SQL_CONTEXT_SELECT_FROM
                  cSql += aRet[SR_TABLE_INFO_QUALIFIED_NAME]
               ELSE
                  AAdd(aTables, aRet[SR_TABLE_INFO_TABLE_NAME])
                  AAdd(aQualifiedTables, aRet[SR_TABLE_INFO_QUALIFIED_NAME])
               ENDIF
               IF nContext == SQL_CONTEXT_UPDATE
                  SR_SolveFilters(aFilters, aRet, , nSystemID)
                  cSql +=  NEWLINE + " SET" + NEWLINE + "  "
               ENDIF
               IF nContext == SQL_CONTEXT_DELETE
                  SR_SolveFilters(aFilters, aRet, , nSystemID)
               ENDIF
               IF nContext == SQL_CONTEXT_INSERT
                  cSql +=  NEWLINE + IDENTSPACE + "  "
               ENDIF
            ELSE
               uData := IIf(uData + 1 <= Len(aParam), IIf(HB_IsBlock(aParam[uData + 1]), Eval(aParam[uData + 1]), aParam[uData + 1]), "##PARAM_" + StrZero(uData + 1, 3) + "_NOT_SUPPLIED##")
               IF nContext != SQL_CONTEXT_SELECT_FROM
                  cSql += uData
               ELSE
                  AAdd(aTables, uData)
                  AAdd(aQualifiedTables, uData)
               ENDIF
               IF nContext == SQL_CONTEXT_UPDATE
                  cSql +=  NEWLINE + " SET" + NEWLINE + "  "
               ENDIF
               IF nContext == SQL_CONTEXT_INSERT
                  cSql +=  NEWLINE + IDENTSPACE + "  "
               ENDIF
            ENDIF
            PASSTHROUGH
         Case SQL_PCODE_TABLE_BINDVAR
            SKIPFWD
            IF lParseTableName
               aRet := Eval(s_bTableInfo, &uData, nSystemId)
               AAdd(aTables, aRet[SR_TABLE_INFO_TABLE_NAME])
               AAdd(aQualifiedTables, aRet[SR_TABLE_INFO_QUALIFIED_NAME])
               IF nContext == SQL_CONTEXT_UPDATE
                  SR_SolveFilters(aFilters, aRet, , nSystemID)
                  cSql +=  NEWLINE + " SET" + NEWLINE + "  "
               ENDIF
               IF nContext == SQL_CONTEXT_DELETE
                  SR_SolveFilters(aFilters, aRet, , nSystemID)
               ENDIF
               IF nContext == SQL_CONTEXT_INSERT
                  cSql +=  NEWLINE + IDENTSPACE + "  "
               ENDIF
            ELSE
               uData := &uData
               AAdd(aTables, uData)
               AAdd(aQualifiedTables, uData)
               IF nContext == SQL_CONTEXT_UPDATE
                  cSql +=  NEWLINE + " SET" + NEWLINE + "  "
               ENDIF
               IF nContext == SQL_CONTEXT_INSERT
                  cSql +=  NEWLINE + IDENTSPACE + "  "
               ENDIF
            ENDIF
            PASSTHROUGH
         Case SQL_PCODE_COLUMN_LIST_SEPARATOR
            IF nContext != SQL_CONTEXT_SELECT_FROM
               cSql += "," + NEWLINE + IDENTSPACE + "  "
            ENDIF
            PASSTHROUGH
         Case SQL_PCODE_START_EXPR
            IF nContext != SQL_CONTEXT_SELECT_FROM
               FIX_PRE_WHERE
               cSql += "("
               RECURSIVE_CALL
            ELSE
               SKIPFWD
               uData := "(" + SR_SQLCodeGen2(apCode, aParam, nSystemId, lIdent, @nIP, nContext, @nSpaces, lParseTableName)
               AAdd(aTables, uData)
               AAdd(aQualifiedTables, uData)
               Exit
            ENDIF
         Case SQL_PCODE_STOP_EXPR
            cSql += ")"
            nDepht--
            PASSTHROUGH
         Case SQL_PCODE_NOT_EXPR
            FIX_PRE_WHERE
            cSql += " NOT "
            PASSTHROUGH
         Case SQL_PCODE_FUNC_DATE
            Switch nSystemId
            Case SQLRDD_RDBMS_MSSQL7
               cSql += "getdate() "
               Exit
            Case SQLRDD_RDBMS_ORACLE
               cSql += "SYSDATE "
               Exit
            Case SQLRDD_RDBMS_IBMDB2
            Case SQLRDD_RDBMS_FIREBR
            Case SQLRDD_RDBMS_FIREBR3
            Case SQLRDD_RDBMS_FIREBR4
            Case SQLRDD_RDBMS_FIREBR5
            Case SQLRDD_RDBMS_POSTGR
               cSql += "CURRENT_DATE "
               Exit
            Case SQLRDD_RDBMS_MYSQL
            Case SQLRDD_RDBMS_MARIADB
               cSql += "CURDATE() "
               Exit
            SR_OTHERWISE
               cSql += "CURRENT_DATE "
            EndSwitch
            PASSTHROUGH
         Case SQL_PCODE_FUNC_COUNT
            cSql += "COUNT("
            RECURSIVE_CALL
         Case SQL_PCODE_FUNC_COUNT_AST
            cSql += "COUNT(*"
            RECURSIVE_CALL
         Case SQL_PCODE_FUNC_ABS
            FIX_PRE_WHERE
            cSql += "ABS("
            RECURSIVE_CALL
         Case SQL_PCODE_FUNC_AVG
            FIX_PRE_WHERE
            Switch nSystemId
            Case SQLRDD_RDBMS_ORACLE
            Case SQLRDD_RDBMS_MSSQL7
               cSql += "AVG("
               Exit
            SR_OTHERWISE
               cSql += "AVERAGE("
            EndSwitch
            RECURSIVE_CALL
         Case SQL_PCODE_FUNC_ISNULL
            FIX_PRE_WHERE
            Switch nSystemId
            Case SQLRDD_RDBMS_MSSQL7
               cSql += "ISNULL("
               Exit
            Case SQLRDD_RDBMS_ORACLE
               cSql += "NVL("
               Exit
            Case SQLRDD_RDBMS_IBMDB2
               cSql += "VALUE("
               Exit
            Case SQLRDD_RDBMS_POSTGR
            Case SQLRDD_RDBMS_MYSQL
            Case SQLRDD_RDBMS_MARIADB
               cSql += "COALESCE("
               Exit
            SR_OTHERWISE
               cSql += "ISNULL("
            EndSwitch
            RECURSIVE_CALL
         Case SQL_PCODE_FUNC_MAX
            FIX_PRE_WHERE
            cSql += "MAX("
            RECURSIVE_CALL
         Case SQL_PCODE_FUNC_MIN
            FIX_PRE_WHERE
            cSql += "MIN("
            RECURSIVE_CALL
         Case SQL_PCODE_FUNC_POWER
            FIX_PRE_WHERE
            cSql += "POWER("
            RECURSIVE_CALL
         Case SQL_PCODE_FUNC_ROUND
            FIX_PRE_WHERE
            cSql += "ROUND("
            RECURSIVE_CALL
         Case SQL_PCODE_FUNC_SUBSTR
            FIX_PRE_WHERE
            Switch nSystemId
            Case SQLRDD_RDBMS_MSSQL7
            Case SQLRDD_RDBMS_SYBASE
               cSql += "SUBSTRING("
               Exit
            SR_OTHERWISE
               cSql += "SUBSTR("
            EndSwitch
            RECURSIVE_CALL
         Case SQL_PCODE_FUNC_SUBSTR2
            FIX_PRE_WHERE
            Switch nSystemId
            Case SQLRDD_RDBMS_MSSQL7
            Case SQLRDD_RDBMS_SYBASE
               cSql += "SUBSTRING("
               Exit
            SR_OTHERWISE
               cSql += "SUBSTR("
            EndSwitch
            RECURSIVE_CALL
         Case SQL_PCODE_FUNC_SUM
            FIX_PRE_WHERE
            cSql += "SUM("
            RECURSIVE_CALL
         Case SQL_PCODE_FUNC_TRIM
            FIX_PRE_WHERE
            Switch nSystemId
            Case SQLRDD_RDBMS_MSSQL7
               cSql += "dbo.trim("
               Exit
            SR_OTHERWISE
               cSql += "TRIM("
            EndSwitch
            RECURSIVE_CALL
         Case SQL_PCODE_SELECT_ITEM_ASTERISK
            cSql += "*"
            PASSTHROUGH
         Case SQL_PCODE_SELECT_ITEM_ALIAS_ASTER
            SKIPFWD
            cSql += SR_DBQUALIFY(uData, nSystemID) + ".*"
            PASSTHROUGH
         Case SQL_PCODE_SELECT_ALL
            PASSTHROUGH
         Case SQL_PCODE_SELECT_DISTINCT
            cSql += "DISTINCT "
            PASSTHROUGH
         Case SQL_PCODE_SELECT_NO_LIMIT
            PASSTHROUGH
         Case SQL_PCODE_SELECT_LIMIT
            SKIPFWD
            Switch nSystemId
            Case SQLRDD_RDBMS_MSSQL7
            Case SQLRDD_RDBMS_CACHE
               cSql += "TOP " + LTrim(Str(uData)) + " "
               Exit
            Case SQLRDD_RDBMS_FIREBR
            Case SQLRDD_RDBMS_FIREBR3
            Case SQLRDD_RDBMS_FIREBR4
            Case SQLRDD_RDBMS_FIREBR5
            Case SQLRDD_RDBMS_INFORM
               cSql += "FIRST " + LTrim(Str(uData)) + " "
               Exit
            Case SQLRDD_RDBMS_MYSQL
            Case SQLRDD_RDBMS_MARIADB
            Case SQLRDD_RDBMS_POSTGR
               cTrailler := " LIMIT " + LTrim(Str(uData)) + " "
               Exit
            Case SQLRDD_RDBMS_IBMDB2
               cTrailler := " fetch first " + LTrim(Str(uData)) + " rows only"
            EndSwitch
            PASSTHROUGH
         Case SQL_PCODE_SELECT_ORDER_ASC
            SKIPFWD
            IF uData == SQL_PCODE_COLUMN_ALIAS
               SKIPFWD
               cSql += SR_DBQUALIFY(uData, nSystemID) + "."
               SKIPFWD
            ENDIF
            Switch uData
            Case SQL_PCODE_COLUMN_NAME_BINDVAR
               SKIPFWD
               cSql += SR_DBQUALIFY(&uData, nSystemID) + " ASC"
               IF nSystemId == SQLRDD_RDBMS_ORACLE
                  cSql += " NULLS FIRST"
               ENDIF
               Exit
            Case SQL_PCODE_COLUMN_NAME_PARAM
               SKIPFWD
               GETPARAM_VAL_2
               cSql += SR_DBQUALIFY(uData, nSystemID) + " ASC"
               IF nSystemId == SQLRDD_RDBMS_ORACLE
                  cSql += " NULLS FIRST"
               ENDIF
               Exit
            SR_OTHERWISE
               SKIPFWD
               cSql += SR_DBQUALIFY(uData, nSystemID) + " ASC"
               IF nSystemId == SQLRDD_RDBMS_ORACLE
                  cSql += " NULLS FIRST"
               ENDIF
            EndSwitch
            PASSTHROUGH
         Case SQL_PCODE_SELECT_ORDER_DESC
            SKIPFWD
            IF uData == SQL_PCODE_COLUMN_ALIAS
               SKIPFWD
               cSql += SR_DBQUALIFY(uData, nSystemID) + "."
               SKIPFWD
            ENDIF
            Switch uData
            Case SQL_PCODE_COLUMN_NAME_BINDVAR
               SKIPFWD
               cSql += SR_DBQUALIFY(&uData, nSystemID) + " DESC"
               IF nSystemId == SQLRDD_RDBMS_ORACLE
                  cSql += " NULLS FIRST"
               ENDIF
               Exit
            Case SQL_PCODE_COLUMN_NAME_PARAM
               SKIPFWD
               GETPARAM_VAL_2
               cSql += SR_DBQUALIFY(uData, nSystemID) + " DESC"
               IF nSystemId == SQLRDD_RDBMS_ORACLE
                  cSql += " NULLS FIRST"
               ENDIF
               Exit
            SR_OTHERWISE
               SKIPFWD
               cSql += SR_DBQUALIFY(uData, nSystemID) + " DESC"
               IF nSystemId == SQLRDD_RDBMS_ORACLE
                  cSql += " NULLS FIRST"
               ENDIF
            EndSwitch
            PASSTHROUGH
         Case SQL_PCODE_SELECT_ORDER
            cSql += NEWLINE + IDENTSPACE + " ORDER BY "
            nContext := SQL_CONTEXT_SELECT_ORDER
            PASSTHROUGH
         Case SQL_PCODE_SELECT_NO_ORDER
            nContext := SQL_CONTEXT_SELECT_ORDER
            PASSTHROUGH
         Case SQL_PCODE_SELECT_NO_GROUPBY
            nContext := SQL_CONTEXT_SELECT_GROUP
            PASSTHROUGH
         Case SQL_PCODE_SELECT_GROUPBY
            cSql += NEWLINE + IDENTSPACE + " GROUP BY "
            nContext := SQL_CONTEXT_SELECT_GROUP
            PASSTHROUGH
         Case SQL_PCODE_SELECT_FROM
            cSqlCols := cSql
            cSql := ""
            nContext := SQL_CONTEXT_SELECT_FROM
            PASSTHROUGH
         Case SQL_PCODE_SELECT_UNION

            // FROM and JOIN will be included now

            IF !Empty(cSqlCols)

               cTmp := cSql
               cSql := cSqlCols
               cSql += NEWLINE + IDENTSPACE + "FROM" + NEWLINE + IDENTSPACE + "  "
               cAtual := "$"
               cAtual2 := "$"

               ASort(aOuters,,, {|x, y|x[1] > y[1] .AND. x[2] > y[2]})

               For Each outer In aOuters
                  IF outer[1] != cAtual .AND. SR_ENUMINDEX(outer) > 1
                     cSql += ", "
                     cSql += SR_CRLF
                  ELSEIF outer[1] = cAtual .AND. outer[2] = cAtual2
                     cSql += " AND "
                  ELSEIF SR_ENUMINDEX(outer) > 1
                     cSql += SR_CRLF
                  ENDIF

                  IF outer[1] != cAtual
                     nPos := AScan(aAlias, SR_DBQUALIFY(outer[1], nSystemID))
                     IF nPos == 0
                        nPos := AScan(aTables, outer[1])
                     ENDIF
                     cSql += aQualifiedTables[nPos] + " " + aAlias[nPos] + NEWLINE + IDENTSPACE
                     nPos := AScan(aAlias, SR_DBQUALIFY(outer[2], nSystemID))
                     IF nPos == 0
                        nPos := AScan(aTables, outer[2])
                     ENDIF
                     cSql += cJoinWords(outer[4], nSystemID) + aQualifiedTables[nPos] + " " + aAlias[nPos] + " ON " + outer[3]
                  ELSEIF outer[1] = cAtual .AND. outer[2] = cAtual2
                     cSql += outer[3]
                  ELSE
                     nPos := AScan(aAlias, SR_DBQUALIFY(outer[2], nSystemID))
                     IF nPos == 0
                        nPos := AScan(aTables, outer[2])
                     ENDIF
                     cSql += cJoinWords(outer[4], nSystemID) + aQualifiedTables[nPos]  + " " + aAlias[nPos] + " ON " + outer[3]
                  ENDIF
                  cAtual := outer[1]
                  cAtual2 := outer[2]
               Next

               For Each outer In aOuters
                  nPos := AScan(aAlias, SR_DBQUALIFY(outer[2], nSystemID))

                  IF nPos == 0
                     nPos := AScan(aTables, outer[2])
                  ENDIF

                  IF nPos > 0
                     ADel(aTables, nPos)
                     ADel(aQualifiedTables, nPos)
                     ASize(aTables, Len(aTables) - 1)
                     ASize(aQualifiedTables, Len(aQualifiedTables) - 1)
                     ADel(aAlias, nPos)
                     ASize(aAlias, Len(aAlias) - 1)
                  ENDIF

                  nPos := AScan(aAlias, SR_DBQUALIFY(outer[1], nSystemID))

                  IF nPos == 0
                     nPos := AScan(aTables, outer[1])
                  ENDIF

                  IF nPos > 0
                     ADel(aTables, nPos)
                     ASize(aTables, Len(aTables) - 1)
                     ADel(aQualifiedTables, nPos)
                     ASize(aQualifiedTables, Len(aQualifiedTables) - 1)
                     ADel(aAlias, nPos)
                     ASize(aAlias, Len(aAlias) - 1)
                  ENDIF

               Next

               IF Len(aTables) > 0 .AND. Len(aOuters) > 0
                  cSql += ", " + SR_CRLF
               ENDIF

               For Each cTbl In aQualifiedTables
                  cSql += cTbl + " " + aAlias[SR_ENUMINDEX(cTbl)] + " " + IIf(Left(cTbl, 1) != "(", TABLE_OPTIMIZER, "") + IIf(SR_ENUMINDEX(cTbl) < Len(aTables), "," + NEWLINE + IDENTSPACE + "  ", "")
               Next

               cSql += cTmp + cTrailler
               cTrailler := ""

            ENDIF

            cSql += NEWLINE + IDENTSPACE + " UNION" + NEWLINE + IDENTSPACE + "  "

            aLJoins := {}             // A, B, Expression
            aTables := {}             // TableName
            aQualifiedTables := {}
            aAlias := {}
            aOuters := {}
            cSqlCols := ""

            nContext := SQL_CONTEXT_SELECT_UNION
            PASSTHROUGH

         Case SQL_PCODE_SELECT_UNION_ALL

            // FROM and JOIN will be included now

            IF !Empty(cSqlCols)

               IF nSystemId == SQLRDD_RDBMS_ORACLE

                  cTmp := cSql
                  cSql := cSqlCols
                  cSql += NEWLINE + IDENTSPACE + "FROM" + NEWLINE + IDENTSPACE + "  "
                  cAtual := "$"
                  cAtual2 := "$"
                  //ASort(aOuters, , , {|x, y|x[1] > y[1] .AND. x[2] > y[2]})

                  For Each outer In aOuters
                     //IF outer[1] != cAtual .AND. SR_ENUMINDEX(outer) > 1
                     //   cSql += ", "
                     //   cSql += SR_CRLF
                     //ELSEIF outer[1] = cAtual .AND. outer[2] = cAtual2
                     IF outer[1] = cAtual .AND. outer[2] = cAtual2
                        cSql += " AND "
                     ELSEIF SR_ENUMINDEX(outer) > 1
                        cSql += SR_CRLF
                     ENDIF

                     IF SR_ENUMINDEX(outer) = 1
                        //IF outer[1] != cAtual
                        nPos := AScan(aAlias, SR_DBQUALIFY(outer[1], nSystemID))
                        IF nPos == 0
                           nPos := AScan(aTables, outer[1])
                        ENDIF
                        cSql += aQualifiedTables[nPos] + " " + aAlias[nPos] + NEWLINE + IDENTSPACE
                        nPos := AScan(aAlias, SR_DBQUALIFY(outer[2], nSystemID))
                        IF nPos == 0
                           nPos := AScan(aTables, outer[2])
                        ENDIF
                        cSql += cJoinWords(outer[4], nSystemID) + aQualifiedTables[nPos] + " " + aAlias[nPos] + " ON " + outer[3]
                     ELSEIF outer[1] = cAtual .AND. outer[2] = cAtual2
                        cSql += outer[3]
                     ELSE
                        nPos := AScan(aAlias, SR_DBQUALIFY(outer[2], nSystemID))
                        IF nPos == 0
                           nPos := AScan(aTables, outer[2])
                        ENDIF
                        cSql += cJoinWords(outer[4], nSystemID) + aQualifiedTables[nPos]  + " " + aAlias[nPos] + " ON " + outer[3]
                     ENDIF
                     cAtual := outer[1]
                     cAtual2 := outer[2]
                  Next

               ELSE

                  cTmp := cSql
                  cSql := cSqlCols
                  cSql += NEWLINE + IDENTSPACE + "FROM" + NEWLINE + IDENTSPACE + "  "
                  cAtual := "$"
                  cAtual2 := "$"

                  ASort(aOuters, , , {|x, y|x[1] > y[1] .AND. x[2] > y[2]})

                  For Each outer In aOuters
                     IF outer[1] != cAtual .AND. SR_ENUMINDEX(outer) > 1
                        cSql += ", "
                        cSql += SR_CRLF
                     ELSEIF outer[1] = cAtual .AND. outer[2] = cAtual2
                        cSql += " AND "
                     ELSEIF SR_ENUMINDEX(outer) > 1
                        cSql += SR_CRLF
                     ENDIF

                     IF outer[1] != cAtual
                        nPos := AScan(aAlias, SR_DBQUALIFY(outer[1], nSystemID))
                        IF nPos == 0
                           nPos := AScan(aTables, outer[1])
                        ENDIF
                        cSql += aQualifiedTables[nPos] + " " + aAlias[nPos] + NEWLINE + IDENTSPACE
                        nPos := AScan(aAlias, SR_DBQUALIFY(outer[2], nSystemID))
                        IF nPos == 0
                           nPos := AScan(aTables, outer[2])
                        ENDIF
                        cSql += cJoinWords(outer[4], nSystemID) + aQualifiedTables[nPos] + " " + aAlias[nPos] + " ON " + outer[3]
                     ELSEIF outer[1] = cAtual .AND. outer[2] = cAtual2
                        cSql += outer[3]
                     ELSE
                        nPos := AScan(aAlias, SR_DBQUALIFY(outer[2], nSystemID))
                        IF nPos == 0
                           nPos := AScan(aTables, outer[2])
                        ENDIF
                        cSql += cJoinWords(outer[4], nSystemID) + aQualifiedTables[nPos]  + " " + aAlias[nPos] + " ON " + outer[3]
                     ENDIF
                     cAtual := outer[1]
                     cAtual2 := outer[2]
                  Next

               ENDIF

               For Each outer In aOuters
                  nPos := AScan(aAlias, SR_DBQUALIFY(outer[2], nSystemID))

                  IF nPos == 0
                     nPos := AScan(aTables, outer[2])
                  ENDIF

                  IF nPos > 0
                     ADel(aTables, nPos)
                     ADel(aQualifiedTables, nPos)
                     ASize(aTables, Len(aTables) - 1)
                     ASize(aQualifiedTables, Len(aQualifiedTables) - 1)
                     ADel(aAlias, nPos)
                     ASize(aAlias, Len(aAlias) - 1)
                  ENDIF

                  nPos := AScan(aAlias, SR_DBQUALIFY(outer[1], nSystemID))

                  IF nPos == 0
                     nPos := AScan(aTables, outer[1])
                  ENDIF

                  IF nPos > 0
                     ADel(aTables, nPos)
                     ASize(aTables, Len(aTables) - 1)
                     ADel(aQualifiedTables, nPos)
                     ASize(aQualifiedTables, Len(aQualifiedTables) - 1)
                     ADel(aAlias, nPos)
                     ASize(aAlias, Len(aAlias) - 1)
                  ENDIF

               Next

               IF Len(aTables) > 0 .AND. Len(aOuters) > 0
                  cSql += ", " + SR_CRLF
               ENDIF

               For Each cTbl In aQualifiedTables
                  cSql += cTbl + " " + aAlias[SR_ENUMINDEX(cTbl)] + " " + IIf(Left(cTbl, 1) != "(", TABLE_OPTIMIZER, "") + IIf(SR_ENUMINDEX(cTbl) < Len(aTables), "," + NEWLINE + IDENTSPACE + "  ", "")
               Next

               cSql += cTmp + cTrailler
               cTrailler := ""

            ENDIF

            aLJoins := {}             // A, B, Expression
            aTables := {}             // TableName
            aQualifiedTables := {}
            aAlias := {}
            aOuters := {}
            cSqlCols := ""

            cSql += NEWLINE + IDENTSPACE + " UNION ALL" + NEWLINE + IDENTSPACE + "  "
            nContext := SQL_CONTEXT_SELECT_UNION
            PASSTHROUGH
         Case SQL_PCODE_INSERT_NO_LIST
            PASSTHROUGH
         Case SQL_PCODE_OPERATOR_BASE
            PASSTHROUGH
         Case SQL_PCODE_OPERATOR_IN
            cSql += " IN "
            PASSTHROUGH
         Case SQL_PCODE_OPERATOR_NOT_IN
            cSql += " NOT IN "
            PASSTHROUGH
         Case SQL_PCODE_OPERATOR_IS_NULL
            cSql += " IS NULL "
            PASSTHROUGH
         Case SQL_PCODE_OPERATOR_IS_NOT_NULL
            cSql += " IS NOT NULL "
            PASSTHROUGH
         Case SQL_PCODE_OPERATOR_AND
            IF       nIP + 8 <= Len(apCode) ;
               .AND. apCode[nIP + 1] == SQL_PCODE_OPERATOR_BASE ;
               .AND. apCode[nIP + 2] == SQL_PCODE_COLUMN_ALIAS ;
               .AND. apCode[nIP + 4] == SQL_PCODE_COLUMN_NAME ;
               .AND. SR_IsComparOp(apCode[nIP + 6]) ;
               .AND. IIf(!SR_IsComparNullOp(apCode[nIP + 6]), apCode[nIP + 7] == SQL_PCODE_COLUMN_BY_VALUE, .T.) ;
               .AND. (nFlt := AScan(aOuters, {|x|Upper(x[2]) == Upper(apCode[nIP + 3])})) > 0

               aOuters[nFlt, 3] += " AND " + SR_DBQUALIFY(apCode[nIP+3], nSystemID) + "." + SR_DBQUALIFY(apCode[nIP + 5], nSystemID) + SR_ComparOpText(apCode[nIP + 6]) + IIf(!SR_IsComparNullOp(apCode[nIP + 6]), SR_SQLQuotedString(apCode[nIP + 8], nSystemID), "" )
               nIP += IIf(SR_IsComparNullOp(apCode[nIP + 6]), 7, 9)
               Exit
            ELSEIF nIP + 1 <= Len(apCode) .AND. apCode[nIP + 1] == SQL_PCODE_OPERATOR_LEFT_OUTER_JOIN
               PASSTHROUGH
            ELSE
               IF nContext == SQL_CONTEXT_SELECT_PRE_WHERE .OR. nContext == SQL_CONTEXT_SELECT_PRE_WHERE2
                  FIX_PRE_WHERE
               ELSE
                  IF nContext == SQL_CONTEXT_SELECT_WHERE
                     nContext := SQL_CONTEXT_SELECT_PRE_WHERE2
                  ELSE
                     cSql += " AND "
                  ENDIF
               ENDIF
               PASSTHROUGH
            ENDIF
         Case SQL_PCODE_OPERATOR_OR
            IF nContext == SQL_CONTEXT_SELECT_PRE_WHERE .OR. nContext == SQL_CONTEXT_SELECT_PRE_WHERE2
               BREAK SQL_SINTAX_ERROR_OUTER_JOIN_OR
            ELSE
               cSql += " OR "
            ENDIF
            PASSTHROUGH
         Case SQL_PCODE_OPERATOR_EQ
            cSql += " = "
            PASSTHROUGH
         Case SQL_PCODE_OPERATOR_NE
            cSql += " != "
            PASSTHROUGH
         Case SQL_PCODE_OPERATOR_GT
            cSql += " > "
            PASSTHROUGH
         Case SQL_PCODE_OPERATOR_GE
            cSql += " >= "
            PASSTHROUGH
         Case SQL_PCODE_OPERATOR_LT
            cSql += " < "
            PASSTHROUGH
         Case SQL_PCODE_OPERATOR_LE
            cSql += " <= "
            PASSTHROUGH
         Case SQL_PCODE_OPERATOR_LIKE
            cSql += " LIKE "
            PASSTHROUGH
         Case SQL_PCODE_OPERATOR_NOT_LIKE
            cSql += " NOT LIKE "
            PASSTHROUGH
         Case SQL_PCODE_OPERATOR_PLUS
            cSql += " + "
            PASSTHROUGH
         Case SQL_PCODE_OPERATOR_MINUS
            cSql += " - "
            PASSTHROUGH
         Case SQL_PCODE_OPERATOR_MULT
            cSql += " * "
            PASSTHROUGH
         Case SQL_PCODE_OPERATOR_DIV
            cSql += " / "
            PASSTHROUGH
         Case SQL_PCODE_OPERATOR_CONCAT
            Switch nSystemId
            Case SQLRDD_RDBMS_MSSQL7
               cSql += " + "
               Exit
            Case SQLRDD_RDBMS_ORACLE
            Case SQLRDD_RDBMS_POSTGR
            Case SQLRDD_RDBMS_MYSQL
            Case SQLRDD_RDBMS_MARIADB
               cSql += " || "
            EndSwitch
            PASSTHROUGH
         Case SQL_PCODE_OPERATOR_JOIN
            Switch nSystemId
            Case SQLRDD_RDBMS_MSSQL7
               cSql += " = "
               Exit
            Case SQLRDD_RDBMS_ORACLE
               cSql += " = "
            EndSwitch
            PASSTHROUGH
         Case SQL_PCODE_OPERATOR_LEFT_OUTER_JOIN
            SKIPFWD
            IF uData == SQL_PCODE_COLUMN_ALIAS
               SKIPFWD
               AAdd(aOuters, {uData, , , 1})
               SKIPFWD
            ELSE
               BREAK SQL_SINTAX_ERROR_OUTER_JOIN
            ENDIF

            IF uData == SQL_PCODE_COLUMN_NAME
               SKIPFWD
               aOuters[Len(aOuters), 3] := SR_DBQUALIFY(aOuters[Len(aOuters), 1], nSystemID) + "." + SR_DBQUALIFY(uData, nSystemID)
               SKIPFWD
            ELSE
               BREAK SQL_SINTAX_ERROR_OUTER_JOIN
            ENDIF

            aOuters[Len(aOuters), 3] += " = "

            IF uData == SQL_PCODE_COLUMN_ALIAS
               SKIPFWD
               aOuters[Len(aOuters), 2] := uData
               SKIPFWD
            ELSE
               BREAK SQL_SINTAX_ERROR_OUTER_JOIN
            ENDIF

            IF uData == SQL_PCODE_COLUMN_NAME
               SKIPFWD
               aOuters[Len(aOuters), 3] += SR_DBQUALIFY(aOuters[Len(aOuters), 2], nSystemID) + "." + SR_DBQUALIFY(uData, nSystemID)
               SKIPFWD
            ELSE
               BREAK SQL_SINTAX_ERROR_OUTER_JOIN
            ENDIF

            Exit

         Case SQL_PCODE_OPERATOR_RIGHT_OUTER_JOIN
            SKIPFWD
            IF uData == SQL_PCODE_COLUMN_ALIAS
               SKIPFWD
               AAdd(aOuters, {uData, , , 2})
               SKIPFWD
            ELSE
               BREAK SQL_SINTAX_ERROR_OUTER_JOIN
            ENDIF

            IF uData == SQL_PCODE_COLUMN_NAME
               SKIPFWD
               aOuters[Len(aOuters), 3] := SR_DBQUALIFY(aOuters[Len(aOuters), 1], nSystemID) + "." + SR_DBQUALIFY(uData, nSystemID)
               SKIPFWD
            ELSE
               BREAK SQL_SINTAX_ERROR_OUTER_JOIN
            ENDIF

            aOuters[Len(aOuters), 3] += " = "

            IF uData == SQL_PCODE_COLUMN_ALIAS
               SKIPFWD
               aOuters[Len(aOuters), 2] := uData
               SKIPFWD
            ELSE
               BREAK SQL_SINTAX_ERROR_OUTER_JOIN
            ENDIF

            IF uData == SQL_PCODE_COLUMN_NAME
               SKIPFWD
               aOuters[Len(aOuters), 3] += SR_DBQUALIFY(aOuters[Len(aOuters), 2], nSystemID) + "." + SR_DBQUALIFY(uData, nSystemID)
               SKIPFWD
            ELSE
               BREAK SQL_SINTAX_ERROR_OUTER_JOIN
            ENDIF

            Exit

         SR_OTHERWISE
            nIP++
         EndSwitch

      EndDo

      cSql += SELECT_OPTIMIZER2

      // FROM and JOIN will be included now

      IF !Empty(cSqlCols)

         IF nSystemId == SQLRDD_RDBMS_ORACLE

            cTmp := cSql
            cSql := cSqlCols
            cSql += NEWLINE + IDENTSPACE + "FROM" + NEWLINE + IDENTSPACE + "  "
            cAtual := "$"
            cAtual2 := "$"
            //ASort(aOuters, , , {|x, y|x[1] > y[1] .AND. x[2] > y[2]})

            For Each outer In aOuters
               //IF outer[1] != cAtual .AND. SR_ENUMINDEX(outer) > 1
               //   cSql += ", "
               //   cSql += SR_CRLF
               //ELSEIF outer[1] = cAtual .AND. outer[2] = cAtual2
               IF outer[1] = cAtual .AND. outer[2] = cAtual2
                  cSql += " AND "
               ELSEIF SR_ENUMINDEX(outer) > 1
                  cSql += SR_CRLF
               ENDIF

               IF SR_ENUMINDEX(outer) = 1
                  //IF outer[1] != cAtual
                  nPos := AScan(aAlias, SR_DBQUALIFY(outer[1], nSystemID))
                  IF nPos == 0
                     nPos := AScan(aTables, outer[1])
                  ENDIF
                  cSql += aQualifiedTables[nPos] + " " + aAlias[nPos] + NEWLINE + IDENTSPACE
                  nPos := AScan(aAlias, SR_DBQUALIFY(outer[2], nSystemID))
                  IF nPos == 0
                     nPos := AScan(aTables, outer[2])
                  ENDIF
                  cSql += cJoinWords(outer[4], nSystemID) + aQualifiedTables[nPos] + " " + aAlias[nPos] + " ON " + outer[3]
               ELSEIF outer[1] = cAtual .AND. outer[2] = cAtual2
                  cSql += outer[3]
               ELSE
                  nPos := AScan(aAlias, SR_DBQUALIFY(outer[2], nSystemID))
                  IF nPos == 0
                     nPos := AScan(aTables, outer[2])
                  ENDIF
                  cSql += cJoinWords(outer[4], nSystemID) + aQualifiedTables[nPos]  + " " + aAlias[nPos] + " ON " + outer[3]
               ENDIF
               cAtual := outer[1]
               cAtual2 := outer[2]
            Next

         ELSE

            cTmp := cSql
            cSql := cSqlCols
            cSql += NEWLINE + IDENTSPACE + "FROM" + NEWLINE + IDENTSPACE + "  "
            cAtual := "$"
            cAtual2 := "$"

            ASort(aOuters, , , {|x, y|x[1] > y[1] .AND. x[2] > y[2]})

            For Each outer In aOuters
               IF outer[1] != cAtual .AND. SR_ENUMINDEX(outer) > 1
                  cSql += ", "
                  cSql += SR_CRLF
               ELSEIF outer[1] = cAtual .AND. outer[2] = cAtual2
                  cSql += " AND "
               ELSEIF SR_ENUMINDEX(outer) > 1
                  cSql += SR_CRLF
               ENDIF

               IF outer[1] != cAtual
                  nPos := AScan(aAlias, SR_DBQUALIFY(outer[1], nSystemID))
                  IF nPos == 0
                     nPos := AScan(aTables, outer[1])
                  ENDIF
                  cSql += aQualifiedTables[nPos] + " " + aAlias[nPos] + NEWLINE + IDENTSPACE
                  nPos := AScan(aAlias, SR_DBQUALIFY(outer[2], nSystemID))
                  IF nPos == 0
                     nPos := AScan(aTables, outer[2])
                  ENDIF
                  cSql += cJoinWords(outer[4], nSystemID) + aQualifiedTables[nPos] + " " + aAlias[nPos] + " ON " + outer[3]
               ELSEIF outer[1] = cAtual .AND. outer[2] = cAtual2
                  cSql += outer[3]
               ELSE
                  nPos := AScan(aAlias, SR_DBQUALIFY(outer[2], nSystemID))
                  IF nPos == 0
                     nPos := AScan(aTables, outer[2])
                  ENDIF
                  cSql += cJoinWords(outer[4], nSystemID) + aQualifiedTables[nPos]  + " " + aAlias[nPos] + " ON " + outer[3]
               ENDIF
               cAtual := outer[1]
               cAtual2 := outer[2]
            Next

         ENDIF

         For Each outer In aOuters
            nPos := AScan(aAlias, SR_DBQUALIFY(outer[2], nSystemID))

            IF nPos == 0
               nPos := AScan(aTables, outer[2])
            ENDIF

            IF nPos > 0
               ADel(aTables, nPos)
               ASize(aTables, Len(aTables) - 1)
               ADel(aQualifiedTables, nPos)
               ASize(aQualifiedTables, Len(aQualifiedTables) - 1)
               ADel(aAlias, nPos)
               ASize(aAlias, Len(aAlias) - 1)
            ENDIF

            nPos := AScan(aAlias, SR_DBQUALIFY(outer[1], nSystemID))

            IF nPos == 0
               nPos := AScan(aTables, outer[1])
            ENDIF

            IF nPos > 0
               ADel(aTables, nPos)
               ASize(aTables, Len(aTables) - 1)
               ADel(aQualifiedTables, nPos)
               ASize(aQualifiedTables, Len(aQualifiedTables) - 1)
               ADel(aAlias, nPos)
               ASize(aAlias, Len(aAlias) - 1)
            ENDIF

         Next

         IF Len(aTables) > 0 .AND. Len(aOuters) > 0
            cSql += ", " + SR_CRLF
         ENDIF

         For Each cTbl In aQualifiedTables
            cSql += cTbl + " " + aAlias[SR_ENUMINDEX(cTbl)] + " " + IIf(Left(cTbl, 1) != "(", TABLE_OPTIMIZER, "") + IIf(SR_ENUMINDEX(cTbl) < Len(aTables), "," + NEWLINE + IDENTSPACE + "  ", "")
         Next

         cSql += cTmp + cTrailler
         cTrailler := ""

      ENDIF

   RECOVER USING nErrorId

      IF HB_IsObject(nErrorId)
         Eval(bError, nErrorId)
      ELSE
         SR_SQLParseError(, , "", nErrorId, , bError)
      ENDIF

   END SEQUENCE

   IF lIdent
      nSpaces -= 2
   ENDIF

   HB_SYMBOL_UNUSED(aLJoins)
   HB_SYMBOL_UNUSED(uData)
   HB_SYMBOL_UNUSED(cTrailler)

   Return cSQL

// Quoting xBase DataTypes

FUNCTION SR_SQLQuotedString(uData, nSystemID, lNotNull)

   Local cType := ValType(uData)
   Local uElement
   Local cRet := ""

   Default(lNotNull, .F.)

   IF (!lNotNull) .AND. Empty(uData)
      Return "NULL"
   ENDIF

   IF lNotNull .AND. Empty(uData) .AND. cType $ "CM"
      Return "'" + " " + "'"
   ENDIF

   Switch cType

   Case "C"
   Case "M"
      IF nSystemID == SQLRDD_RDBMS_POSTGR
         Return "E'" + RTrim(SR_ESCAPESTRING(uData, nSystemID)) + "'"
      ELSE
         Return "'" + RTrim(SR_ESCAPESTRING(uData, nSystemID)) + "'"
      ENDIF

   Case "D"
      Switch nSystemID
      Case SQLRDD_RDBMS_ORACLE
         Return "TO_DATE('" + RTrim(DToS(uData)) + "','YYYYMMDD')"
      Case SQLRDD_RDBMS_IBMDB2
      Case SQLRDD_RDBMS_ADABAS
         Return "'" + Transform(DToS(uData), "@R 9999-99-99") + "'"
      Case SQLRDD_RDBMS_SQLBAS
         Return "'" + SR_dtosdot(uData) + "'"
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
      Case SQLRDD_RDBMS_MYSQL
      Case SQLRDD_RDBMS_MARIADB
         Return "str_to_date( '" + DToS(uData) + "', '%Y%m%d' )"
      SR_OTHERWISE
         Return "'" + DToS(uData) + "'"
      EndSwitch

   Case "N"
      Return LTrim(Str(uData))

   Case "L"
      Switch nSystemID
      Case SQLRDD_RDBMS_POSTGR
         Return IIf(uData, "true", "false")
      Case SQLRDD_RDBMS_INFORM
         Return IIf(uData, "'t'", "'f'")
      SR_OTHERWISE
         Return IIf(uData, "1", "0")
      EndSwitch

   Case "A"
      For Each uElement In uData
         cRet += IIf(Empty(cRet), "", ", ") + SR_SQLQuotedString(uElement, nSystemID, lNotNull)
      Next
      Return cRet

   Case "O"
      cRet := SR_STRTOHEX(HB_Serialize(uData))
      Return SR_SQLQuotedString(SR_SQL_SERIALIZED_SIGNATURE + Str(Len(cRet), 10) + cRet, nSystemID, lNotNull)

   EndSwitch

Return "NULL"

// SQLBASE date format

FUNCTION SR_dtosdot(dData)

   Local cData := DToS(dData)

Return SubStr(cData, 1, 4) + "-" + SubStr(cData, 5, 2) + "-" + SubStr(cData, 7, 2)

// YYYY.MM.DD

FUNCTION SR_dtoDot(dData)

   Local cData := DToS(dData)

Return SubStr(cData, 1, 4) + "." + SubStr(cData, 5, 2) + "." + SubStr(cData, 7, 2)

// MMDDYYYY

FUNCTION SR_dtous(dData)

   Local cData := DToS(dData)

Return SubStr(cData, 5, 2) + SubStr(cData, 7, 2) + SubStr(cData, 1, 4)

// Error Handler

Static Function SR_SQLParseError(arg1, arg2, cDescr, nCode, cOper, oError)

   Local uRet
   Local oErr := ErrorNew()

   IF arg1 != NIL .AND. arg2 != NIL
      oErr:Args := {arg1, arg2}
   ENDIF

   Default(nCode, 0)
   Default(cDescr, "SQLPARSER Error")

   oErr:GenCode := 20000 + nCode
   oErr:CanDefault := .F.
   oErr:Severity := ES_ERROR
   oErr:CanRetry := .T.
   oErr:CanSubstitute := .F.
   oErr:Description := cDescr
   oErr:Filename := ""
   oErr:SubSystem := "SQLCodGen"
   oErr:Operation := cOper
   oErr:OsCode := 0

   uRet := Eval(oError, oErr)

Return uRet

// SQL Filters
//
//  Expected filter format example:  "<ALIAS>.ColumnName IS NULL"

Static Function SR_SolveFilters(aFilters, aRet, cAlias, nSystemID)

   Local i

   IF !(HB_IsArray(aRet) .AND. Len(aRet) >= 2 .AND. HB_IsChar(aRet[1]))
      Return .F.
   ENDIF

   Default(nSystemID, SR_GetConnection():nSystemID)
   Default(cAlias, SR_DBQUALIFY(aRet[SR_TABLE_INFO_TABLE_NAME], nSystemID))

   For i := 1 To Len(aRet[SR_TABLE_INFO_FILTERS])
      IF SR_EvalFilters()
         AAdd(aFilters, &(StrTran(aRet[SR_TABLE_INFO_FILTERS, i], "<ALIAS>", cAlias)))
      ELSE
         AAdd(aFilters, StrTran(aRet[SR_TABLE_INFO_FILTERS, i], "<ALIAS>", cAlias ))
      ENDIF
   Next i

Return .T.

// Startup settings

Procedure __SR_StartSQL()

   s_bTableInfo := {|cTableName, nSystemID|SR_TableAttr(cTableName, nSystemID)}
   s_bIndexInfo := {|cIndexName, nSystemID|SR_IndexAttr(cIndexName, nSystemID)}
   s_bNextRecord := {||++s_nRecordNum}
   s_aJoinWords := Array(SR_SUPPORTED_DATABASES)
   aFill(s_aJoinWords, {" LEFT OUTER JOIN ", " RIGHT OUTER JOIN ", " LEFT JOIN ", " RIGHT JOIN ", " JOIN "})

Return

//------------------------------------------------------------------------

FUNCTION SR_SetTableInfoBlock(b)

   IF !HB_IsBlock(b)
      Return .F.
   ENDIF

   s_bTableInfo := b

Return .T.

//------------------------------------------------------------------------

FUNCTION SR_SetIndexInfoBlock(b)

   IF !HB_IsBlock(b)
      Return .F.
   ENDIF

   s_bIndexInfo := b

Return .T.

//------------------------------------------------------------------------

FUNCTION SR_GetTableInfoBlock()

Return s_bTableInfo

//------------------------------------------------------------------------

FUNCTION SR_GetIndexInfoBlock()

Return s_bIndexInfo

//------------------------------------------------------------------------

FUNCTION SR_SetNextRecordBlock(b)

   IF !HB_IsBlock(b)
      Return .F.
   ENDIF

   s_bNextRecord := b

Return .T.

//------------------------------------------------------------------------

FUNCTION SR_GetNextRecordBlock()

Return s_bNextRecord

// Version Report

FUNCTION SR_ParserVersion()

   Local nVers := 1

Return nVers

// Debug Functions

FUNCTION SR_pCodeDescr(nCode)

   Local nFound

   Static apCode := {{"SQL_PCODE_SELECT",                     0}, ;
                     {"SQL_PCODE_INSERT",                     1}, ;
                     {"SQL_PCODE_UPDATE",                     2}, ;
                     {"SQL_PCODE_DELETE",                     3}, ;
                     {"SQL_PCODE_COLUMN_NAME",                4}, ;
                     {"SQL_PCODE_COLUMN_BY_VALUE",            5}, ;
                     {"SQL_PCODE_COLUMN_PARAM",               6}, ;
                     {"SQL_PCODE_COLUMN_BINDVAR",             7}, ;
                     {"SQL_PCODE_COLUMN_ALIAS",               8}, ;
                     {"SQL_PCODE_COLUMN_NO_AS",               9}, ;
                     {"SQL_PCODE_COLUMN_AS",                  10}, ;
                     {"SQL_PCODE_COLUMN_NAME_BINDVAR",        11}, ;
                     {"SQL_PCODE_COLUMN_NAME_PARAM",          12}, ;
                     {"SQL_PCODE_COLUMN_PARAM_NOTNULL",       13}, ;
                     {"SQL_PCODE_LOCK",                       20}, ;
                     {"SQL_PCODE_NOLOCK",                     21}, ;
                     {"SQL_PCODE_NO_WHERE",                   22}, ;
                     {"SQL_PCODE_WHERE",                      23}, ;
                     {"SQL_PCODE_TABLE_NAME",                 25}, ;
                     {"SQL_PCODE_TABLE_NO_ALIAS",             26}, ;
                     {"SQL_PCODE_TABLE_ALIAS",                27}, ;
                     {"SQL_PCODE_TABLE_PARAM",                28}, ;
                     {"SQL_PCODE_TABLE_BINDVAR",              29}, ;
                     {"SQL_PCODE_COLUMN_LIST_SEPARATOR",      80}, ;
                     {"SQL_PCODE_START_EXPR",                 100}, ;
                     {"SQL_PCODE_STOP_EXPR",                  101}, ;
                     {"SQL_PCODE_NOT_EXPR",                   102}, ;
                     {"SQL_PCODE_FUNC_COUNT_AST",             200}, ;
                     {"SQL_PCODE_FUNC_COUNT",                 201}, ;
                     {"SQL_PCODE_FUNC_ABS",                   202}, ;
                     {"SQL_PCODE_FUNC_AVG",                   203}, ;
                     {"SQL_PCODE_FUNC_ISNULL",                204}, ;
                     {"SQL_PCODE_FUNC_MAX",                   205}, ;
                     {"SQL_PCODE_FUNC_MIN",                   206}, ;
                     {"SQL_PCODE_FUNC_POWER              ",   207}, ;
                     {"SQL_PCODE_FUNC_ROUND              ",   208}, ;
                     {"SQL_PCODE_FUNC_SUBSTR             ",   209}, ;
                     {"SQL_PCODE_FUNC_SUBSTR2            ",   210}, ;
                     {"SQL_PCODE_FUNC_SUM                ",   211}, ;
                     {"SQL_PCODE_FUNC_TRIM               ",   212}, ;
                     {"SQL_PCODE_FUNC_DATE               ",   213}, ;
                     {"SQL_PCODE_SELECT_ITEM_ASTERISK    ",   300}, ;
                     {"SQL_PCODE_SELECT_ITEM_ALIAS_ASTER ",   301}, ;
                     {"SQL_PCODE_SELECT_ALL              ",   302}, ;
                     {"SQL_PCODE_SELECT_DISTINCT         ",   303}, ;
                     {"SQL_PCODE_SELECT_NO_LIMIT         ",   304}, ;
                     {"SQL_PCODE_SELECT_LIMIT            ",   305}, ;
                     {"SQL_PCODE_SELECT_ORDER_ASC        ",   306}, ;
                     {"SQL_PCODE_SELECT_ORDER_DESC       ",   307}, ;
                     {"SQL_PCODE_SELECT_ORDER            ",   308}, ;
                     {"SQL_PCODE_SELECT_NO_ORDER         ",   309}, ;
                     {"SQL_PCODE_SELECT_NO_GROUPBY       ",   310}, ;
                     {"SQL_PCODE_SELECT_GROUPBY          ",   311}, ;
                     {"SQL_PCODE_SELECT_FROM             ",   312}, ;
                     {"SQL_PCODE_SELECT_UNION            ",   313}, ;
                     {"SQL_PCODE_SELECT_UNION_ALL        ",   314}, ;
                     {"SQL_PCODE_INSERT_NO_LIST          ",   400}, ;
                     {"SQL_PCODE_INSERT_VALUES           ",   401}, ;
                     {"SQL_PCODE_OPERATOR_BASE           ",   1000}, ;
                     {"SQL_PCODE_OPERATOR_IN             ",   1002}, ;
                     {"SQL_PCODE_OPERATOR_NOT_IN         ",   1003}, ;
                     {"SQL_PCODE_OPERATOR_IS_NULL        ",   1004}, ;
                     {"SQL_PCODE_OPERATOR_IS_NOT_NULL    ",   1005}, ;
                     {"SQL_PCODE_OPERATOR_AND            ",   1006}, ;
                     {"SQL_PCODE_OPERATOR_OR             ",   1007}, ;
                     {"SQL_PCODE_OPERATOR_EQ             ",   1008}, ;
                     {"SQL_PCODE_OPERATOR_NE             ",   1009}, ;
                     {"SQL_PCODE_OPERATOR_GT             ",   1010}, ;
                     {"SQL_PCODE_OPERATOR_GE             ",   1011}, ;
                     {"SQL_PCODE_OPERATOR_LT             ",   1012}, ;
                     {"SQL_PCODE_OPERATOR_LE             ",   1013}, ;
                     {"SQL_PCODE_OPERATOR_LIKE           ",   1014}, ;
                     {"SQL_PCODE_OPERATOR_NOT_LIKE       ",   1020}, ;
                     {"SQL_PCODE_OPERATOR_PLUS           ",   1015}, ;
                     {"SQL_PCODE_OPERATOR_MINUS          ",   1016}, ;
                     {"SQL_PCODE_OPERATOR_MULT           ",   1017}, ;
                     {"SQL_PCODE_OPERATOR_DIV            ",   1018}, ;
                     {"SQL_PCODE_OPERATOR_CONCAT         ",   1019}, ;
                     {"SQL_PCODE_OPERATOR_JOIN           ",   1100}, ;
                     {"SQL_PCODE_OPERATOR_LEFT_OUTER_JOIN",   1101}, ;
                     {"SQL_PCODE_OPERATOR_RIGHT_OUTER_JOIN",  1102}}

   IF !HB_IsNumeric(nCode)
      Return nCode
   ENDIF

   nFound := AScan(apCode, {|x|x[2] == nCode})

   IF nFound > 0
      Return apCode[nFound, 1]
   ENDIF

Return nCode

//------------------------------------------------------------------------

FUNCTION SR_TableAttr(cTableName, nSystemID)

   // Translates "c:\data\accounts\chart.dbf" to "DATA_ACCONTS_CHART"

   Local aRet
   Local cOwner := ""
   Local cSlash

   HB_SYMBOL_UNUSED(cOwner)

   IF SubStr(cTableName, 2, 1) == ":"
      // Remove drive letter
      cTableName := SubStr(cTableName, 3)
   ENDIF

   IF "\" $ cTableName .OR. "/" $ cTableName    // This may keep compatible with xHB 1.2
      IF "/" $ cTableName
        cSlash := "/"
      ELSE
        cSlash := "\"
      ENDIF
      IF SubStr(cTableName, 2, RAt(cSlash, cTableName) - 2) == CurDir()
         cTableName := SubStr(cTableName, RAt(cSlash, cTableName) + 1)
      ENDIF
   ENDIF

   cTableName := StrTran(AllTrim(Lower(cTableName)), ".dbf", "_dbf")
   cTableName := StrTran(cTableName, ".ntx", "")
   cTableName := StrTran(cTableName, ".cdx", "")
   cTableName := StrTran(cTableName, "\", "_")
   IF SubStr(cTableName, 1, 1) == "/"
      cTableName := SubStr(cTableName, 2)
   ENDIF
   cTableName := StrTran(cTableName, "/", "_")
   cTableName := StrTran(cTableName, ".", "_")
   cTableName := AllTrim(cTableName)

   IF Len(cTableName) > 30
      cTableName := SubStr(cTableName, Len(cTableName) - 30 + 1)
   ENDIF

   cOwner := SR_SetGlobalOwner()
   IF (!Empty(cOwner)) .AND. Right(cOwner, 1) != "."
      cOwner += "."
   ENDIF

   aRet := {Upper(cTableName),;
            {},;
            "",;
            SR_TABLE_INFO_RELATION_TYPE_OUTER_JOIN,;
            SR_SetGlobalOwner(),;
            NIL,;
            "",;
            .T.,;
            .T.,;
            .T.,;
            .F.,;
            ,;
            ,;
            ,;
            cOwner + SR_DBQUALIFY(cTableName, nSystemID) }

Return aRet

//------------------------------------------------------------------------

FUNCTION SR_IndexAttr(cTableName, nSystemID)

   // Translates "c:\data\accounts\chart.dbf" to "DATA_ACCONTS_CHART"

   Local aRet
   Local cSlash

   HB_SYMBOL_UNUSED(nSystemID)

   IF SubStr(cTableName, 2, 1) == ":"
      // Remove drive letter
      cTableName := SubStr(cTableName, 3)
   ENDIF

   IF "\" $ cTableName .OR. "/" $ cTableName    // This may keep compatible with xHB 1.2
      IF "/" $ cTableName
        cSlash := "/"
      ELSE
        cSlash := "\"
      ENDIF
      IF SubStr(cTableName, 2, RAt(cSlash, cTableName) - 2) == CurDir()
         cTableName := SubStr(cTableName, RAt(cSlash, cTableName) + 1)
      ENDIF
   ENDIF

   cTableName := StrTran(AllTrim(Lower(cTableName)), ".dbf", "_dbf")
   cTableName := StrTran(cTableName, ".ntx", "")
   cTableName := StrTran(cTableName, ".cdx", "")
   cTableName := StrTran(cTableName, "\", "_")
   IF SubStr(cTableName, 1, 1) == "/"
      cTableName := SubStr(cTableName, 2)
   ENDIF
   cTableName := StrTran(cTableName, "/", "_")
   cTableName := StrTran(cTableName, ".", "_")
   cTableName := AllTrim(cTableName)

   IF Len(cTableName) > 30
      cTableName := SubStr(cTableName, Len(cTableName) - 30 + 1)
   ENDIF

   aRet := {Upper(cTableName), {}, "", SR_TABLE_INFO_RELATION_TYPE_OUTER_JOIN, SR_SetGlobalOwner(), .F., "", .T., .T., .T., .F., ,}

Return aRet

//------------------------------------------------------------------------

#if 0
Static Function SR_IsComparOp(nOp) // changed to C code

   Switch nOp
   Case SQL_PCODE_OPERATOR_EQ
   Case SQL_PCODE_OPERATOR_NE
   Case SQL_PCODE_OPERATOR_GT
   Case SQL_PCODE_OPERATOR_GE
   Case SQL_PCODE_OPERATOR_LT
   Case SQL_PCODE_OPERATOR_LE
   Case SQL_PCODE_OPERATOR_LIKE
   Case SQL_PCODE_OPERATOR_NOT_LIKE
   Case SQL_PCODE_OPERATOR_IS_NULL
   Case SQL_PCODE_OPERATOR_IS_NOT_NULL
      Return .T.
   EndSwitch

Return .F.
#endif

//------------------------------------------------------------------------

#if 0
Static Function SR_IsComparNullOp(nOp) // changed to C code

   Switch nOp
   Case SQL_PCODE_OPERATOR_IS_NULL
   Case SQL_PCODE_OPERATOR_IS_NOT_NULL
      Return .T.
   EndSwitch

Return .F.
#endif

//------------------------------------------------------------------------

#if 0
Static Function SR_ComparOpText(nOp) // changed to C code

   Local cSql := ""

   Switch nOp
   Case SQL_PCODE_OPERATOR_EQ
      cSql += " = "
      Exit
   Case SQL_PCODE_OPERATOR_NE
      cSql += " != "
      Exit
   Case SQL_PCODE_OPERATOR_GT
      cSql += " > "
      Exit
   Case SQL_PCODE_OPERATOR_GE
      cSql += " >= "
      Exit
   Case SQL_PCODE_OPERATOR_LT
      cSql += " < "
      Exit
   Case SQL_PCODE_OPERATOR_LE
      cSql += " <= "
      Exit
   Case SQL_PCODE_OPERATOR_LIKE
      cSql += " LIKE "
      Exit
   Case SQL_PCODE_OPERATOR_NOT_LIKE
      cSql += " NOT LIKE "
      Exit
   Case SQL_PCODE_OPERATOR_IS_NULL
      cSql += " IS NULL "
      Exit
   Case SQL_PCODE_OPERATOR_IS_NOT_NULL
      cSql += " IS NOT NULL "
   EndSwitch

Return cSql
#endif

//------------------------------------------------------------------------

#pragma BEGINDUMP

#include <hbapi.h>
#include "hbsql.ch"

HB_FUNC_STATIC(SR_ISCOMPAROP)
{
  switch (hb_parni(1)) {
  case SQL_PCODE_OPERATOR_EQ:
  case SQL_PCODE_OPERATOR_NE:
  case SQL_PCODE_OPERATOR_GT:
  case SQL_PCODE_OPERATOR_GE:
  case SQL_PCODE_OPERATOR_LT:
  case SQL_PCODE_OPERATOR_LE:
  case SQL_PCODE_OPERATOR_LIKE:
  case SQL_PCODE_OPERATOR_NOT_LIKE:
  case SQL_PCODE_OPERATOR_IS_NULL:
  case SQL_PCODE_OPERATOR_IS_NOT_NULL:
    hb_retl(HB_TRUE);
    break;
  default:
    hb_retl(HB_FALSE);
  }
}

HB_FUNC_STATIC(SR_ISCOMPARNULLOP)
{
  switch (hb_parni(1)) {
  case SQL_PCODE_OPERATOR_IS_NULL:
  case SQL_PCODE_OPERATOR_IS_NOT_NULL:
    hb_retl(HB_TRUE);
    break;
  default:
    hb_retl(HB_FALSE);
  }
}

HB_FUNC_STATIC(SR_COMPAROPTEXT)
{
  switch (hb_parni(1)) {
  case SQL_PCODE_OPERATOR_EQ:
    hb_retc(" = ");
    break;
  case SQL_PCODE_OPERATOR_NE:
    hb_retc(" != ");
    break;
  case SQL_PCODE_OPERATOR_GT:
    hb_retc(" > ");
    break;
  case SQL_PCODE_OPERATOR_GE:
    hb_retc(" >= ");
    break;
  case SQL_PCODE_OPERATOR_LT:
    hb_retc(" < ");
    break;
  case SQL_PCODE_OPERATOR_LE:
    hb_retc(" <= ");
    break;
  case SQL_PCODE_OPERATOR_LIKE:
    hb_retc(" LIKE ");
    break;
  case SQL_PCODE_OPERATOR_NOT_LIKE:
    hb_retc(" NOT LIKE ");
    break;
  case SQL_PCODE_OPERATOR_IS_NULL:
    hb_retc(" IS NULL ");
    break;
  case SQL_PCODE_OPERATOR_IS_NOT_NULL:
    hb_retc(" IS NOT NULL ");
    break;
  default:
    hb_retc("");
  }
}

#pragma ENDDUMP

//------------------------------------------------------------------------
