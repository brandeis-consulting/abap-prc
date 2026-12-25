@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'Processed Message'
@Metadata.allowExtensions: true

@UI.headerInfo: { typeName: 'Message',
                  typeNamePlural: 'Messages',
                  title: { type: #STANDARD, value: 'MessageTextTranslated' } }

@UI.lineItem: [ { criticality: 'MessageSeverityCode' } ]

// Table on the object page of the processed object: the newest first. Referenced by the
// facet (PRESENTATIONVARIANT_REFERENCE) - a table does not pick it up by itself.
@UI.presentationVariant: [ { qualifier: 'pvNewestFirst',
                             sortOrder: [ { by: 'CreatedAt', direction: #DESC } ],
                             visualizations: [ { type: #AS_LINEITEM } ] } ]

define view entity ZC_PRC_ProcessedMessage
  as projection on ZR_PRC_ProcessedMessageTP
{
  key UUID,

      ProcessedObjectUUID,
      ProcessedStepUUID,

      // Persisted text (language of the processing user), not displayed
      @UI.identification: null
      @UI.lineItem: null
      @UI.hidden: true
      MessageText,

      // Displayed text in the logon language
      @ObjectModel.virtualElementCalculatedBy: 'ABAP:ZCL_PRC_MESSAGE_TEXT'
      @EndUserText.label: 'Message Text'
      @UI.identification: [ { position: 20 } ]
      @UI.lineItem: [ { position: 10,
                        importance: #HIGH,
                        criticality: 'MessageSeverityCode',
                        criticalityRepresentation: #WITH_ICON } ]
      virtual MessageTextTranslated : zprc_message_text,

      MessageClass,
      MessageNumber,
      MessageSeverity,
      MessageSeverityCode,
      MessageVariable1,
      MessageVariable2,
      MessageVariable3,
      MessageVariable4,
      IsHeader,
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
      CreatedBy,
      CreatedAt,

      _ProcessedStep   : redirected to parent ZC_PRC_ProcessedStep,
      _ProcessedObject : redirected to ZC_PRC_ProcessedObject
}
