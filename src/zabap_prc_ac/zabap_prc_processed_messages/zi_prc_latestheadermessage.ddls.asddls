@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'Header Message of the Latest Step'
@Metadata.allowExtensions: true
@ObjectModel.usageType: { serviceQuality: #B, sizeCategory: #L, dataClass: #TRANSACTIONAL }

// Current messages of the processed objects: every error of the latest step and its
// header of any type. An object with two errors has two rows, one per message group;
// a message that the step has twice is one row.
// Objects of a simulation run are shown with their run only: they cannot be resumed.
define view entity ZI_PRC_LatestHeaderMessage
  as select from ZI_PRC_ProcessedObject  as ProcessedObject
    inner join   ZI_PRC_ProcessedMessage as Message on Message.ProcessedStepUUID = ProcessedObject.LatestStepUUID
{
  key Message.ProcessedStepUUID             as StepUUID,
  key Message.MessageClass,
  key Message.MessageNumber,
  key Message.MessageSeverity,
  key Message.MessageVariable1,
  key Message.MessageVariable2,
  key Message.MessageVariable3,
  key Message.MessageVariable4,
  key Message.MessageText,

      ProcessedObject.UUID                  as ProcessedObjectUUID,
      ProcessedObject.ExternalProcessedObjectID,
      ProcessedObject.ProcessName,
      Message.StartState,
      Message.EndState,
      Message.MessageSeverityCode,
      max( Message.CreatedBy )              as CreatedBy,
      max( Message.CreatedAt )              as CreatedAt
}
where
  (
       Message.IsHeader        = 'X'
    or Message.MessageSeverity = 'E'
  )
  and (
       ProcessedObject.Simulation is null
    or ProcessedObject.Simulation = ''
  )
group by
  Message.ProcessedStepUUID,
  Message.MessageClass,
  Message.MessageNumber,
  Message.MessageSeverity,
  Message.MessageVariable1,
  Message.MessageVariable2,
  Message.MessageVariable3,
  Message.MessageVariable4,
  Message.MessageText,
  ProcessedObject.UUID,
  ProcessedObject.ExternalProcessedObjectID,
  ProcessedObject.ProcessName,
  Message.StartState,
  Message.EndState,
  Message.MessageSeverityCode
