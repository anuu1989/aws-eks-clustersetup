package controllers

import (
	"context"
	"fmt"
	"time"

	"github.com/go-logr/logr"
	appsv1 "k8s.io/api/apps/v1"
	corev1 "k8s.io/api/core/v1"
	"k8s.io/apimachinery/pkg/api/errors"
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
	"k8s.io/apimachinery/pkg/runtime"
	"k8s.io/apimachinery/pkg/types"
	ctrl "sigs.k8s.io/controller-runtime"
	"sigs.k8s.io/controller-runtime/pkg/client"
	"sigs.k8s.io/controller-runtime/pkg/controller/controllerutil"

	samplev1alpha1 "github.com/example/sample-operator/api/v1alpha1"
)

const (
	sampleResourceFinalizer = "sample.example.com/finalizer"
)

// SampleResourceReconciler reconciles a SampleResource object
type SampleResourceReconciler struct {
	client.Client
	Scheme *runtime.Scheme
	Log    logr.Logger
}

// +kubebuilder:rbac:groups=sample.example.com,resources=sampleresources,verbs=get;list;watch;create;update;patch;delete
// +kubebuilder:rbac:groups=sample.example.com,resources=sampleresources/status,verbs=get;update;patch
// +kubebuilder:rbac:groups=sample.example.com,resources=sampleresources/finalizers,verbs=update
// +kubebuilder:rbac:groups=apps,resources=deployments,verbs=get;list;watch;create;update;patch;delete
// +kubebuilder:rbac:groups=core,resources=services,verbs=get;list;watch;create;update;patch;delete
// +kubebuilder:rbac:groups=core,resources=pods,verbs=get;list;watch

// Reconcile is part of the main kubernetes reconciliation loop
func (r *SampleResourceReconciler) Reconcile(ctx context.Context, req ctrl.Request) (ctrl.Result, error) {
	log := r.Log.WithValues("sampleresource", req.NamespacedName)

	// Fetch the SampleResource instance
	sampleResource := &samplev1alpha1.SampleResource{}
	err := r.Get(ctx, req.NamespacedName, sampleResource)
	if err != nil {
		if errors.IsNotFound(err) {
			log.Info("SampleResource resource not found. Ignoring since object must be deleted")
			return ctrl.Result{}, nil
		}
		log.Error(err, "Failed to get SampleResource")
		return ctrl.Result{}, err
	}

	// Check if the SampleResource instance is marked to be deleted
	if sampleResource.ObjectMeta.DeletionTimestamp.IsZero() {
		// The object is not being deleted, so register our finalizer
		if !controllerutil.ContainsFinalizer(sampleResource, sampleResourceFinalizer) {
			controllerutil.AddFinalizer(sampleResource, sampleResourceFinalizer)
			if err := r.Update(ctx, sampleResource); err != nil {
				return ctrl.Result{}, err
			}
		}
	} else {
		// The object is being deleted
		if controllerutil.ContainsFinalizer(sampleResource, sampleResourceFinalizer) {
			// Run finalization logic
			if err := r.finalizeSampleResource(ctx, sampleResource); err != nil {
				return ctrl.Result{}, err
			}

			// Remove finalizer
			controllerutil.RemoveFinalizer(sampleResource, sampleResourceFinalizer)
			if err := r.Update(ctx, sampleResource); err != nil {
				return ctrl.Result{}, err
			}
		}
		return ctrl.Result{}, nil
	}

	// Reconcile Deployment
	deployment := &appsv1.Deployment{}
	err = r.Get(ctx, types.NamespacedName{Name: sampleResource.Name, Namespace: sampleResource.Namespace}, deployment)
	if err != nil && errors.IsNotFound(err) {
		// Create new deployment
		dep := r.deploymentForSampleResource(sampleResource)
		log.Info("Creating a new Deployment", "Deployment.Namespace", dep.Namespace, "Deployment.Name", dep.Name)
		err = r.Create(ctx, dep)
		if err != nil {
			log.Error(err, "Failed to create new Deployment", "Deployment.Namespace", dep.Namespace, "Deployment.Name", dep.Name)
			return ctrl.Result{}, err
		}
		// Update status
		r.updateStatus(ctx, sampleResource, "Pending", "Deployment created")
		return ctrl.Result{RequeueAfter: time.Second * 30}, nil
	} else if err != nil {
		log.Error(err, "Failed to get Deployment")
		return ctrl.Result{}, err
	}

	// Update deployment if spec has changed
	if !r.deploymentMatches(deployment, sampleResource) {
		log.Info("Updating Deployment", "Deployment.Namespace", deployment.Namespace, "Deployment.Name", deployment.Name)
		deployment = r.deploymentForSampleResource(sampleResource)
		err = r.Update(ctx, deployment)
		if err != nil {
			log.Error(err, "Failed to update Deployment", "Deployment.Namespace", deployment.Namespace, "Deployment.Name", deployment.Name)
			return ctrl.Result{}, err
		}
		r.updateStatus(ctx, sampleResource, "Updating", "Deployment updated")
		return ctrl.Result{RequeueAfter: time.Second * 30}, nil
	}

	// Reconcile Service
	service := &corev1.Service{}
	err = r.Get(ctx, types.NamespacedName{Name: sampleResource.Name, Namespace: sampleResource.Namespace}, service)
	if err != nil && errors.IsNotFound(err) {
		// Create new service
		svc := r.serviceForSampleResource(sampleResource)
		log.Info("Creating a new Service", "Service.Namespace", svc.Namespace, "Service.Name", svc.Name)
		err = r.Create(ctx, svc)
		if err != nil {
			log.Error(err, "Failed to create new Service", "Service.Namespace", svc.Namespace, "Service.Name", svc.Name)
			return ctrl.Result{}, err
		}
		return ctrl.Result{RequeueAfter: time.Second * 30}, nil
	} else if err != nil {
		log.Error(err, "Failed to get Service")
		return ctrl.Result{}, err
	}

	// Update status based on deployment status
	if deployment.Status.AvailableReplicas == sampleResource.Spec.Replicas {
		r.updateStatus(ctx, sampleResource, "Running", "All replicas are available")
	} else {
		r.updateStatus(ctx, sampleResource, "Pending", fmt.Sprintf("Waiting for replicas: %d/%d", deployment.Status.AvailableReplicas, sampleResource.Spec.Replicas))
	}

	sampleResource.Status.AvailableReplicas = deployment.Status.AvailableReplicas
	sampleResource.Status.ReadyReplicas = deployment.Status.ReadyReplicas
	if err := r.Status().Update(ctx, sampleResource); err != nil {
		log.Error(err, "Failed to update SampleResource status")
		return ctrl.Result{}, err
	}

	return ctrl.Result{RequeueAfter: time.Minute}, nil
}

// deploymentForSampleResource returns a Deployment object
func (r *SampleResourceReconciler) deploymentForSampleResource(sr *samplev1alpha1.SampleResource) *appsv1.Deployment {
	labels := map[string]string{
		"app":        sr.Name,
		"managed-by": "sample-operator",
	}

	replicas := sr.Spec.Replicas
	port := sr.Spec.Port
	if port == 0 {
		port = 8080
	}

	dep := &appsv1.Deployment{
		ObjectMeta: metav1.ObjectMeta{
			Name:      sr.Name,
			Namespace: sr.Namespace,
			Labels:    labels,
		},
		Spec: appsv1.DeploymentSpec{
			Replicas: &replicas,
			Selector: &metav1.LabelSelector{
				MatchLabels: labels,
			},
			Template: corev1.PodTemplateSpec{
				ObjectMeta: metav1.ObjectMeta{
					Labels: labels,
				},
				Spec: corev1.PodSpec{
					Containers: []corev1.Container{{
						Image: sr.Spec.Image,
						Name:  sr.Name,
						Ports: []corev1.ContainerPort{{
							ContainerPort: port,
							Name:          "http",
						}},
						Env:       sr.Spec.Env,
						Resources: sr.Spec.Resources,
					}},
				},
			},
		},
	}

	// Set SampleResource instance as the owner
	ctrl.SetControllerReference(sr, dep, r.Scheme)
	return dep
}

// serviceForSampleResource returns a Service object
func (r *SampleResourceReconciler) serviceForSampleResource(sr *samplev1alpha1.SampleResource) *corev1.Service {
	labels := map[string]string{
		"app":        sr.Name,
		"managed-by": "sample-operator",
	}

	port := sr.Spec.Port
	if port == 0 {
		port = 8080
	}

	svc := &corev1.Service{
		ObjectMeta: metav1.ObjectMeta{
			Name:      sr.Name,
			Namespace: sr.Namespace,
			Labels:    labels,
		},
		Spec: corev1.ServiceSpec{
			Selector: labels,
			Ports: []corev1.ServicePort{{
				Port:     port,
				Name:     "http",
				Protocol: corev1.ProtocolTCP,
			}},
			Type: corev1.ServiceTypeClusterIP,
		},
	}

	// Set SampleResource instance as the owner
	ctrl.SetControllerReference(sr, svc, r.Scheme)
	return svc
}

// deploymentMatches checks if deployment matches the spec
func (r *SampleResourceReconciler) deploymentMatches(dep *appsv1.Deployment, sr *samplev1alpha1.SampleResource) bool {
	if *dep.Spec.Replicas != sr.Spec.Replicas {
		return false
	}
	if len(dep.Spec.Template.Spec.Containers) == 0 {
		return false
	}
	if dep.Spec.Template.Spec.Containers[0].Image != sr.Spec.Image {
		return false
	}
	return true
}

// updateStatus updates the status of SampleResource
func (r *SampleResourceReconciler) updateStatus(ctx context.Context, sr *samplev1alpha1.SampleResource, phase, message string) {
	sr.Status.Phase = phase
	condition := metav1.Condition{
		Type:               "Ready",
		Status:             metav1.ConditionTrue,
		Reason:             phase,
		Message:            message,
		LastTransitionTime: metav1.Now(),
	}
	if phase != "Running" {
		condition.Status = metav1.ConditionFalse
	}

	// Update or append condition
	found := false
	for i, c := range sr.Status.Conditions {
		if c.Type == "Ready" {
			sr.Status.Conditions[i] = condition
			found = true
			break
		}
	}
	if !found {
		sr.Status.Conditions = append(sr.Status.Conditions, condition)
	}
}

// finalizeSampleResource performs cleanup
func (r *SampleResourceReconciler) finalizeSampleResource(ctx context.Context, sr *samplev1alpha1.SampleResource) error {
	r.Log.Info("Finalizing SampleResource", "Name", sr.Name, "Namespace", sr.Namespace)
	// Perform cleanup logic here
	return nil
}

// SetupWithManager sets up the controller with the Manager
func (r *SampleResourceReconciler) SetupWithManager(mgr ctrl.Manager) error {
	return ctrl.NewControllerManagedBy(mgr).
		For(&samplev1alpha1.SampleResource{}).
		Owns(&appsv1.Deployment{}).
		Owns(&corev1.Service{}).
		Complete(r)
}
