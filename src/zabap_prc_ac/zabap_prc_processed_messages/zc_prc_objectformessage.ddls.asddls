@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'Affected Object'
@Metadata.allowExtensions: true

@UI.headerInfo: { typeName: 'Affected Object',
                  typeNamePlural: 'Affected Objects',
                  title: { type: #STANDARD, value: 'ExternalProcessedObjectID' } }

define view entity ZC_PRC_ObjectForMessage
  as projection on ZR_PRC_ObjectForMessageTP
{
  key StepUUID,
  key MessageClass,
  key MessageNumber,
  key MessageSeverity,
  key MessageVariable1,
  key MessageVariable2,
  key MessageVariable3,
  key MessageVariable4,
  key MessageText,

      ProcessedObjectUUID,
      ExternalProcessedObjectID,
      @ObjectModel.text.element: [ 'ProcessNameText' ]
      @UI.textArrangement: #TEXT_FIRST
      ProcessName,
      @ObjectModel.virtualElementCalculatedBy: 'ABAP:ZCL_PRC_NAME_TEXT'
      @EndUserText.label: 'Process Text'
      virtual ProcessNameText : abap.char(60),
      @ObjectModel.text.element: [ 'StartStateText' ]
      @UI.textArrangement: #TEXT_FIRST
      StartState,
      @ObjectModel.virtualElementCalculatedBy: 'ABAP:ZCL_PRC_NAME_TEXT'
      @EndUserText.label: 'Start State Text'
      virtual StartStateText : abap.char(60),
      @ObjectModel.text.element: [ 'EndStateText' ]
      @UI.textArrangement: #TEXT_FIRST
      EndState,
      @ObjectModel.virtualElementCalculatedBy: 'ABAP:ZCL_PRC_NAME_TEXT'
      @EndUserText.label: 'End State Text'
      virtual EndStateText : abap.char(60),
      MessageSeverityCode,
      CreatedBy,
      CreatedAt,

      _Message : redirected to parent ZC_PRC_Message
}
