/*
Copyright 2025.

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
*/

package v1alpha1

import (
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
)

// AlertCollectorSpec defines the desired state of AlertCollector
type AlertCollectorSpec struct {
	// Target resource to monitor (e.g., "spire", "nginx", etc.)
	// +kubebuilder:validation:MinLength=1
	TargetService string `json:"targetService"`

	// Namespace where the target service is running
	// +optional
	TargetNamespace string `json:"targetNamespace,omitempty"`

	// Type of alert to collect (pod, service, deployment, etc.)
	// +kubebuilder:validation:Enum=Pod;Service;Deployment;StatefulSet;DaemonSet
	AlertType string `json:"alertType"`

	// Labels to match for the target resource
	// +optional
	Selector map[string]string `json:"selector,omitempty"`

	// Configuration for data collection
	CollectionConfig CollectionConfig `json:"collectionConfig"`

	// Configuration for LLM analysis
	AnalysisConfig AnalysisConfig `json:"analysisConfig"`

	// Storage configuration for collected data
	StorageConfig StorageConfig `json:"storageConfig"`

	// Triggers that activate the alert collector
	Triggers []Trigger `json:"triggers"`

	// Whether to enable automatic remediation
	// +optional
	EnableRemediation *bool `json:"enableRemediation,omitempty"`
}

// CollectionConfig defines how to collect data
type CollectionConfig struct {
	// Maximum number of log lines to collect
	// +optional
	MaxLogLines *int32 `json:"maxLogLines,omitempty"`

	// Time window for data collection (e.g., "5m", "1h")
	// +optional
	TimeWindow string `json:"timeWindow,omitempty"`

	// Commands to run for data collection
	// +optional
	CustomCommands []string `json:"customCommands,omitempty"`

	// Whether to collect events
	// +optional
	CollectEvents *bool `json:"collectEvents,omitempty"`

	// Whether to collect logs
	// +optional
	CollectLogs *bool `json:"collectLogs,omitempty"`

	// Whether to collect resource metrics
	// +optional
	CollectMetrics *bool `json:"collectMetrics,omitempty"`
}

// AnalysisConfig defines LLM analysis settings
type AnalysisConfig struct {
	// Model configuration reference
	// +optional
	ModelConfig string `json:"modelConfig,omitempty"`

	// Analysis prompt template
	// +optional
	PromptTemplate string `json:"promptTemplate,omitempty"`

	// Whether to include remediation suggestions
	// +optional
	IncludeRemediation *bool `json:"includeRemediation,omitempty"`

	// Whether to include root cause analysis
	// +optional
	IncludeRootCause *bool `json:"includeRootCause,omitempty"`
}

// StorageConfig defines storage settings
type StorageConfig struct {
	// PVC name for storing collected data
	// +optional
	PVCName string `json:"pvcName,omitempty"`

	// Storage class for dynamic provisioning
	// +optional
	StorageClass string `json:"storageClass,omitempty"`

	// Storage size (e.g., "1Gi", "10Gi")
	// +optional
	StorageSize string `json:"storageSize,omitempty"`

	// Retention period for collected data
	// +optional
	RetentionPeriod string `json:"retentionPeriod,omitempty"`
}

// Trigger defines when to activate the alert collector
type Trigger struct {
	// Type of trigger
	// +kubebuilder:validation:Enum=PodCrash;ServiceUnavailable;HighCPU;HighMemory;Custom
	Type string `json:"type"`

	// Custom condition (for Custom trigger type)
	// +optional
	CustomCondition string `json:"customCondition,omitempty"`

	// Threshold for resource-based triggers
	// +optional
	Threshold string `json:"threshold,omitempty"`

	// Duration the condition must persist
	// +optional
	Duration string `json:"duration,omitempty"`
}

// AlertCollectorStatus defines the observed state of AlertCollector
type AlertCollectorStatus struct {
	// Observed generation
	ObservedGeneration int64 `json:"observedGeneration"`

	// Current phase of the alert collector
	// +kubebuilder:validation:Enum=Pending;Collecting;Analyzing;Completed;Failed
	Phase string `json:"phase"`

	// Conditions array
	Conditions []metav1.Condition `json:"conditions,omitempty"`

	// Last collection timestamp
	// +optional
	LastCollectionTime *metav1.Time `json:"lastCollectionTime,omitempty"`

	// Collection count
	CollectionCount int32 `json:"collectionCount"`

	// Analysis results
	// +optional
	AnalysisResults []AnalysisResult `json:"analysisResults,omitempty"`

	// Storage information
	// +optional
	StorageInfo StorageInfo `json:"storageInfo,omitempty"`
}

// AnalysisResult represents a single analysis result
type AnalysisResult struct {
	// Timestamp of the analysis
	Timestamp metav1.Time `json:"timestamp"`

	// Analysis summary
	Summary string `json:"summary"`

	// Root cause analysis
	// +optional
	RootCause string `json:"rootCause,omitempty"`

	// Remediation suggestions
	// +optional
	Remediation string `json:"remediation,omitempty"`

	// Severity level
	// +kubebuilder:validation:Enum=Low;Medium;High;Critical
	Severity string `json:"severity"`

	// Collected data reference
	// +optional
	DataReference string `json:"dataReference,omitempty"`
}

// StorageInfo contains storage-related information
type StorageInfo struct {
	// PVC status
	PVCStatus string `json:"pvcStatus"`

	// Available storage
	AvailableStorage string `json:"availableStorage"`

	// Data size
	DataSize string `json:"dataSize"`
}

// AlertCollector is the Schema for the alertcollectors API
// +kubebuilder:object:root=true
// +kubebuilder:subresource:status
// +kubebuilder:printcolumn:name="Target Service",type="string",JSONPath=".spec.targetService"
// +kubebuilder:printcolumn:name="Alert Type",type="string",JSONPath=".spec.alertType"
// +kubebuilder:printcolumn:name="Phase",type="string",JSONPath=".status.phase"
// +kubebuilder:printcolumn:name="Collection Count",type="integer",JSONPath=".status.collectionCount"
// +kubebuilder:printcolumn:name="Age",type="date",JSONPath=".metadata.creationTimestamp"
type AlertCollector struct {
	metav1.TypeMeta   `json:",inline"`
	metav1.ObjectMeta `json:"metadata,omitempty"`

	Spec   AlertCollectorSpec   `json:"spec,omitempty"`
	Status AlertCollectorStatus `json:"status,omitempty"`
}

// AlertCollectorList contains a list of AlertCollector
// +kubebuilder:object:root=true
type AlertCollectorList struct {
	metav1.TypeMeta `json:",inline"`
	metav1.ListMeta `json:"metadata,omitempty"`
	Items           []AlertCollector `json:"items"`
}

func init() {
	SchemeBuilder.Register(&AlertCollector{}, &AlertCollectorList{})
}
